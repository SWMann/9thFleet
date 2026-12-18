import Link from "next/link";
import { Scroll } from "@/components/admin/Charts";
import { getMatrixIfServing, readNightKey } from "@/lib/matrix";
import { byPhase, echelonName, holderName, matrixStage, resolveParts, sameHolder, taskStage, type Holder, type PartKey, type ResolvedPart } from "@/lib/matrix-rules";
import type { Person, Roll } from "@/lib/operations";

/**
 * An event's standing tasks with names put to them: the spine every
 * operation shares and the module of the event's type, each resolved to the
 * role that holds it at the fleet's stage today, and then to whoever is in a
 * post of that role on the night.
 *
 * Who is in a post is the roll's answer: its holder if they are attending in
 * it, or whoever stands in. A post that exists and is empty is a matter for
 * the stand-in rules, so it is shown as unfilled and is not passed up the
 * chain. Before an event is announced there is no roll, and each post's
 * holder is shown as the plan.
 */

type Seat = { roleId: string; person: Person | null; standIn: boolean; waiting: boolean };

const fullName = (person: Person) => [person.rankName, person.name].filter(Boolean).join(" ");

export async function NightTasks({ kind, kindName, roll, planned, you }: { kind: string; kindName: string; roll: Roll; planned: boolean; you: string }) {
  const matrix = await getMatrixIfServing();
  if (!matrix) return <p className="intro">The tasks could not be read.</p>;
  const stage = matrixStage(matrix.stage);
  const type = matrix.types.find((entry) => entry.key === kind);
  const opens = (key: string) => matrix.types.find((entry) => entry.key === key)?.opensAtStage;
  // The module comes with the type, whatever the stage: the event is being run.
  const tasks = matrix.tasks.filter((task) => task.typeKey === kind || (!task.typeKey && !task.situationSlug && taskStage(task, opens) <= stage));
  if (tasks.length === 0) return <p className="intro">No standing tasks have been set yet.</p>;

  const posts = roll.groups.flatMap((group) => group.posts);
  const people = [...posts.flatMap((post) => [post.holder?.id, post.standIn?.id]), ...roll.extra.map((post) => post.holder?.id)].filter((id): id is string => Boolean(id));
  const key = await readNightKey(matrix.lookup, people);

  const seats: Seat[] = [];
  for (const post of posts) {
    const roleId = key.postRole.get(post.id);
    if (!roleId) continue;
    if (planned) seats.push({ roleId, person: post.holder, standIn: false, waiting: false });
    else if (post.state === "confirmed") seats.push({ roleId, person: post.holder, standIn: false, waiting: false });
    else if (post.state === "stand-in") seats.push({ roleId, person: post.standIn, standIn: true, waiting: false });
    else seats.push({ roleId, person: post.state === "waiting" ? post.holder : null, standIn: false, waiting: post.state === "waiting" });
  }
  for (const post of roll.extra) {
    const roleId = post.role ? key.roleByName.get(post.role.name) : undefined;
    if (roleId) seats.push({ roleId, person: post.holder, standIn: false, waiting: false });
  }

  /** The seats of whoever holds a part, narrowed to those with the speciality where anyone has it. */
  const seatsOf = (held: Holder) => {
    const mine = seats.filter((seat) => seat.roleId === held.roleId);
    if (!held.specialityId) return { seats: mine, speciality: true };
    const qualified = mine.filter((seat) => seat.person && key.holds.get(seat.person.id)?.has(held.specialityId!));
    return qualified.length > 0 ? { seats: qualified, speciality: true } : { seats: mine, speciality: false };
  };
  const isYou = (part: ResolvedPart) => Boolean(part.held && seatsOf(part.held).seats.some((seat) => seat.person?.id === you && !seat.waiting));
  const hands: PartKey[] = ["does", "supervises_command", "supervises_technical", "leads"];
  const lines = tasks.map((task) => {
    const resolved = resolveParts(matrix.lookup, task, stage).filter((part) => hands.includes(part.part));
    return { task, resolved, yours: resolved.some(isYou) };
  });
  const yours = lines.filter((line) => line.yours).length;

  const cell = (resolved: ResolvedPart[], wanted: PartKey[]) => {
    const mine = resolved.filter((part) => wanted.includes(part.part));
    if (mine.length === 0) return <span className="muted">None</span>;
    return mine.map((part, index) => {
      if (!part.held) {
        return (
          <span className="matrix-holder" key={index}>
            <span className="muted">Nobody yet</span>
            <small>For the {holderName(matrix.lookup, part.named)}</small>
          </span>
        );
      }
      const found = seatsOf(part.held);
      const filled = found.seats.filter((seat) => seat.person && !seat.waiting);
      const waiting = found.seats.filter((seat) => seat.waiting).length;
      const empty = found.seats.length - filled.length - waiting;
      const role = matrix.lookup.roles.get(part.held.roleId);
      return (
        <span className="matrix-holder" key={index}>
          {filled.length > 0 ? (
            <strong>
              {filled
                .slice(0, 3)
                .map((seat) => `${fullName(seat.person!)}${seat.standIn ? " (standing in)" : ""}`)
                .join(", ")}
              {filled.length > 3 ? ` and ${filled.length - 3} more` : ""}
            </strong>
          ) : found.seats.length === 0 ? (
            <span className="chip">No post in this force</span>
          ) : (
            <span className="chip chip-amber">{waiting > 0 && empty === 0 ? "Not replied" : "Unfilled"}</span>
          )}
          <small>
            {role?.area ? <Link href={`/roles/${role.area}/${role.slug}`}>{holderName(matrix.lookup, part.held)}</Link> : holderName(matrix.lookup, part.held)}
            {part.part === "supervises_technical" ? ", for the trade" : ""}
            {sameHolder(part.held, part.named) ? "" : `, for the ${holderName(matrix.lookup, part.named)}`}
            {part.held.specialityId && !found.speciality && filled.length > 0 ? ". Nobody here holds the speciality" : ""}
            {filled.length > 0 && empty + waiting > 0 ? `. ${empty + waiting} more ${empty + waiting === 1 ? "post" : "posts"} ${waiting > 0 && empty === 0 ? "not replied" : "unfilled"}` : ""}
          </small>
        </span>
      );
    });
  };

  return (
    <>
      <p className="intro">
        The {tasks.length} standing tasks of {/^[aeiou]/i.test(kindName) ? "an" : "a"} {kindName.toLowerCase()}: the spine every operation shares
        {type && type.tasks > 0 ? `, and the ${type.tasks} of its own type` : ""}. Each is shown with the role that holds it at the fleet&apos;s stage today, and{" "}
        {planned ? "whoever holds a post of that role in this force. The roll decides who is there on the night." : "whoever is in a post of that role on the roll."}{" "}
        {yours > 0 ? `You have a part in ${yours}, marked as yours. ` : ""}
        <Link href={type ? `/operations/types/${type.key}` : "/operations/matrix"}>Who is consulted and told</Link> is on the type&apos;s page.
      </p>
      {matrix.situations.length > 0 ? (
        <p className="chips matrix-drills">
          <span className="chip chip-gold">If the night throws it up</span>
          {matrix.situations.map((situation) => (
            <Link className="chip chip-link" key={situation.slug} href={`/operations/situations/${situation.slug}`}>
              {situation.name}
            </Link>
          ))}
        </p>
      ) : null}
      {byPhase(lines).map((group) => (
        <div className="matrix-phase" key={group.phase}>
          <h3>{group.name}</h3>
          <Scroll label={`Tasks: ${group.name}`}>
            <table className="data data-matrix">
              <thead>
                <tr>
                  <th scope="col">Task</th>
                  <th scope="col">Does</th>
                  <th scope="col">Supervises</th>
                  <th scope="col">Leads</th>
                </tr>
              </thead>
              <tbody>
                {group.lines.map((line) => (
                  <tr key={line.task.id} className={line.yours ? "matrix-yours" : undefined}>
                    <th scope="row">
                      {line.task.task}
                      <small>
                        {line.task.typeKey ? `${kindName}. ` : ""}
                        {echelonName(line.task.echelon)}
                        {line.task.notes ? `. ${line.task.notes}` : ""}
                      </small>
                      {line.yours ? <span className="chip chip-on">Yours</span> : null}
                    </th>
                    <td>{cell(line.resolved, ["does"])}</td>
                    <td>{cell(line.resolved, ["supervises_command", "supervises_technical"])}</td>
                    <td>{cell(line.resolved, ["leads"])}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </Scroll>
        </div>
      ))}
    </>
  );
}
