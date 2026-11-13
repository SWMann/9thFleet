import Link from "next/link";
import { Scroll } from "@/components/admin/Charts";
import { getMatrixIfServing } from "@/lib/matrix";
import { byPhase, holderName, matrixStage, partOf, tasksOfRole, type RoleTask } from "@/lib/matrix-rules";

/**
 * What a role does on an operation night, from the matrix: the tasks it does,
 * leads and supervises at the fleet's stage today, and those it is consulted
 * on. It is drawn for the serving fleet only. The database sends the matrix to
 * nobody else, so for a visitor this is nothing at all.
 */
export async function RoleTasks({ roleSlug, roleName }: { roleSlug: string; roleName: string }) {
  const matrix = await getMatrixIfServing();
  if (!matrix) return null;
  const role = [...matrix.lookup.roles.values()].find((entry) => entry.slug === roleSlug);
  if (!role) return null;
  const stage = matrixStage(matrix.stage);
  const opens = (key: string) => matrix.types.find((type) => type.key === key)?.opensAtStage;
  const all = tasksOfRole(matrix.lookup, matrix.tasks, role.id, stage, opens);
  if (all.length === 0) return null;

  const hands = all.filter((line) => line.parts.some((part) => part.part !== "consulted" && part.part !== "informed"));
  const asked = all.filter((line) => !hands.includes(line) && line.parts.some((part) => part.part === "consulted"));
  const told = all.length - hands.length - asked.length;
  const exists = role.existsFromStage <= matrix.stage;

  const where = (line: RoleTask) => {
    const type = line.task.typeKey ? matrix.types.find((entry) => entry.key === line.task.typeKey) : null;
    const situation = line.task.situationSlug ? matrix.situations.find((entry) => entry.slug === line.task.situationSlug) : null;
    if (type) return <Link href={`/operations/types/${type.key}`}>{type.name}</Link>;
    if (situation) return <Link href={`/operations/situations/${situation.slug}`}>{situation.name}</Link>;
    return <Link href="/operations/matrix#spine">Every operation</Link>;
  };

  return (
    <section className="wrap band" aria-labelledby="night">
      <h2 id="night">
        On an operation <strong>night</strong>
      </h2>
      <p className="intro">
        {exists
          ? `What the ${roleName} does, supervises and leads at the fleet's stage today, from the matrix of who does what.`
          : `The ${roleName} does not exist yet at the fleet's stage, so another role carries these until it does.`}{" "}
        {asked.length > 0 || told > 0
          ? `It is also consulted on ${asked.length} more ${asked.length === 1 ? "task" : "tasks"} and told of ${told}. `
          : ""}
        <Link href="/operations/matrix">See the whole matrix</Link>. Shown to serving members.
      </p>
      {hands.length === 0 ? null : (
        <>
          {byPhase(hands).map((group) => (
            <div className="matrix-phase" key={group.phase}>
              <h3>{group.name}</h3>
              <Scroll label={`${roleName}: ${group.name}`}>
                <table className="data data-matrix">
                  <thead>
                    <tr>
                      <th scope="col">Task</th>
                      <th scope="col">On</th>
                      <th scope="col">Its part</th>
                    </tr>
                  </thead>
                  <tbody>
                    {group.lines.map((line) => (
                      <tr key={line.task.id}>
                        <th scope="row">
                          {line.task.task}
                          {line.task.notes ? <small>{line.task.notes}</small> : null}
                        </th>
                        <td>{where(line)}</td>
                        <td>
                          {line.parts
                            .filter((part) => part.part !== "consulted" && part.part !== "informed")
                            .map((part, index) => (
                              <span className="matrix-holder" key={index}>
                                {partOf(part.part)?.name}
                                {part.carriedFor ? <small>For the {holderName(matrix.lookup, part.carriedFor)}, until that role exists</small> : null}
                              </span>
                            ))}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </Scroll>
            </div>
          ))}
        </>
      )}
    </section>
  );
}

/** How many tasks each role of a list does or leads at the fleet's stage today, by the role's id. Null for anyone but the serving fleet. */
export async function taskCounts(roleIds: string[]): Promise<Record<string, number> | null> {
  const matrix = await getMatrixIfServing();
  if (!matrix) return null;
  const counts: Record<string, number> = {};
  const stage = matrixStage(matrix.stage);
  const opens = (key: string) => matrix.types.find((type) => type.key === key)?.opensAtStage;
  for (const roleId of new Set(roleIds)) {
    const lines = tasksOfRole(matrix.lookup, matrix.tasks, roleId, stage, opens);
    counts[roleId] = lines.filter((line) => line.parts.some((part) => part.part === "does" || part.part === "leads")).length;
  }
  return counts;
}
