import Link from "next/link";
import { Scroll } from "@/components/admin/Charts";
import {
  audienceName,
  byPhase,
  echelonName,
  holderName,
  matrixStageName,
  matrixStages,
  resolveParts,
  sameHolder,
  type Holder,
  type Lookup,
  type MatrixTask,
  type PartKey,
  type ResolvedPart,
} from "@/lib/matrix-rules";

/**
 * The matrix as the fleet reads it: tasks by phase, each with who does it,
 * who supervises, who leads, and who is consulted and told, at one stage of
 * the fleet's growth. Where a role does not exist yet at that stage, the role
 * that carries it is named, with the role it stands for beneath.
 */

/** A link to a role's page, by what a task calls it. */
export function HolderLink({ lookup, holder }: { lookup: Lookup; holder: Holder }) {
  const role = lookup.roles.get(holder.roleId);
  const name = holderName(lookup, holder);
  return role?.area ? <Link href={`/roles/${role.area}/${role.slug}`}>{name}</Link> : <>{name}</>;
}

function Cell({ lookup, resolved, part }: { lookup: Lookup; resolved: ResolvedPart[]; part: PartKey[] }) {
  const mine = resolved.filter((entry) => part.includes(entry.part));
  if (mine.length === 0) return <span className="muted">None</span>;
  // Two roles that fall to the same holder at this stage are one line.
  const seen: ResolvedPart[] = [];
  for (const entry of mine) {
    if (!seen.some((other) => other.part === entry.part && entry.held && sameHolder(other.held, entry.held))) seen.push(entry);
  }
  return (
    <>
      {seen.map((entry, index) => {
        const merged = mine.filter((other) => other.part === entry.part && entry.held && sameHolder(other.held, entry.held) && !sameHolder(other.named, other.held));
        return (
          <span className="matrix-holder" key={`${entry.part}-${index}`}>
            {entry.held ? <HolderLink lookup={lookup} holder={entry.held} /> : <span className="muted">Nobody yet</span>}
            {entry.part === "supervises_technical" ? <small>For the trade</small> : null}
            {entry.held?.specialityId ? <small>A {lookup.roles.get(entry.held.roleId)?.name} with the speciality</small> : null}
            {(entry.held ? merged : [entry]).length > 0 ? (
              <small>For the {(entry.held ? merged : [entry]).map((other) => holderName(lookup, other.named)).join(", ")}</small>
            ) : null}
          </span>
        );
      })}
    </>
  );
}

export function TaskTable({ lookup, tasks, stage, label, phased = true }: { lookup: Lookup; tasks: MatrixTask[]; stage: number; label: string; phased?: boolean }) {
  const groups = phased ? byPhase(tasks.map((task) => ({ task }))) : [{ phase: "drill" as const, name: "", lines: tasks.map((task) => ({ task })) }];
  if (tasks.length === 0) return <p className="intro">Nothing at this stage.</p>;
  return (
    <>
      {groups.map((group) => (
        <div className="matrix-phase" key={group.phase}>
          {group.name && phased ? <h3>{group.name}</h3> : null}
          <Scroll label={`${label}${group.name && phased ? `: ${group.name}` : ""}`}>
            <table className="data data-matrix">
              <thead>
                <tr>
                  <th scope="col">Task</th>
                  <th scope="col">Does</th>
                  <th scope="col">Supervises</th>
                  <th scope="col">Leads</th>
                  <th scope="col">Consulted</th>
                  <th scope="col">Informed</th>
                </tr>
              </thead>
              <tbody>
                {group.lines.map(({ task }) => {
                  const resolved = resolveParts(lookup, task, stage);
                  return (
                    <tr key={task.id}>
                      <th scope="row">
                        {task.task}
                        <small>
                          {echelonName(task.echelon)}
                          {task.notes ? `. ${task.notes}` : ""}
                        </small>
                      </th>
                      <td>
                        <Cell lookup={lookup} resolved={resolved} part={["does"]} />
                      </td>
                      <td>
                        <Cell lookup={lookup} resolved={resolved} part={["supervises_command", "supervises_technical"]} />
                      </td>
                      <td>
                        <Cell lookup={lookup} resolved={resolved} part={["leads"]} />
                      </td>
                      <td>
                        <Cell lookup={lookup} resolved={resolved} part={["consulted"]} />
                      </td>
                      <td>
                        {task.audience ? <span className="matrix-holder">{audienceName(task.audience)}</span> : null}
                        {task.audience && !resolved.some((entry) => entry.part === "informed") ? null : <Cell lookup={lookup} resolved={resolved} part={["informed"]} />}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </Scroll>
        </div>
      ))}
    </>
  );
}

/** The matrix's four sizes of fleet, as links that show the page at each. */
export function StagePicker({ href, shown, fleetStage }: { href: string; shown: number; fleetStage: number }) {
  const today = Math.min(fleetStage, 4);
  return (
    <nav className="filters" aria-label="Show the tasks at a stage of the fleet">
      {matrixStages.map((entry) => (
        <Link
          key={entry.stage}
          className={entry.stage === shown ? "chip chip-link chip-on" : "chip chip-link"}
          href={entry.stage === today ? href : `${href}?stage=${entry.stage}`}
          title={entry.size}
          aria-current={entry.stage === shown ? "true" : undefined}
        >
          {entry.name}
          {entry.stage === today ? " (today)" : ""}
        </Link>
      ))}
    </nav>
  );
}

/** What a stage's view is, in a sentence. */
export const stageLine = (shown: number, fleetStage: number) =>
  shown === Math.min(fleetStage, 4)
    ? `Shown as the fleet stands today, at stage ${fleetStage}: a role that does not exist yet is carried by the one named, for the role beneath it.`
    : `Shown as at ${matrixStageName(shown)}. The fleet is at stage ${fleetStage} today.`;
