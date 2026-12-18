import type { Metadata } from "next";
import Link from "next/link";
import { Suspense } from "react";
import { outsideMatrix } from "@/components/matrix/Outside";
import { StagePicker, TaskTable, stageLine } from "@/components/matrix/TaskTable";
import { PageHead } from "@/components/PageHead";
import { getMatrix, shownStage } from "@/lib/matrix";
import { taskStage } from "@/lib/matrix-rules";

export const metadata: Metadata = {
  title: "Who does what",
  robots: { index: false, follow: false },
};

const title = (
  <>
    Who does <strong>what</strong>
  </>
);

type Props = { searchParams: Promise<{ stage?: string }> };

export default function MatrixPage({ searchParams }: Props) {
  return (
    <Suspense fallback={<PageHead picture="operations" slim title={title} lead="Reading the matrix." />}>
      <MatrixHub searchParams={searchParams} />
    </Suspense>
  );
}

async function MatrixHub({ searchParams }: Props) {
  const [result, params] = await Promise.all([getMatrix(), searchParams]);
  const found = outsideMatrix(result, title);
  if ("page" in found) return found.page;
  const { matrix } = found;
  const stage = shownStage(params.stage, matrix.stage);
  const suffix = stage === Math.min(matrix.stage, 4) ? "" : `?stage=${stage}`;
  const opens = (key: string) => matrix.types.find((type) => type.key === key)?.opensAtStage;
  const spine = matrix.tasks.filter((task) => !task.typeKey && !task.situationSlug);
  const shown = spine.filter((task) => taskStage(task, opens) <= stage);
  const families = [...new Set(matrix.types.map((type) => type.family || "Other"))];

  return (
    <>
      <PageHead
        picture="operations"
        slim
        title={title}
        lead="An operation night is the spine every operation shares, the module of its type, and whichever drills the night throws up. Each task names the role that does it, supervises it and leads it."
      >
        <p className="actions">
          <Link className="button button-quiet" href="/operations">
            Operations
          </Link>
          <Link className="button button-quiet" href="/roles">
            Roles
          </Link>
        </p>
      </PageHead>

      <section className="wrap band" aria-labelledby="types">
        <h2 id="types">
          Types of <strong>operation</strong>
        </h2>
        <p className="intro">Each type adds its own tasks to the spine. A type opens at a stage of the fleet&apos;s growth, and says the least it can sail with.</p>
        {families.map((family) => (
          <div key={family}>
            <h3 className="record-group">{family}</h3>
            <ul className="role-cards">
              {matrix.types
                .filter((type) => (type.family || "Other") === family)
                .map((type) => (
                  <li className={type.opensAtStage <= matrix.stage ? "role-card" : "role-card role-card-later"} key={type.key}>
                    <p className="role-card-chips">
                      {type.opensAtStage <= matrix.stage ? <span className="chip chip-on">Runs now</span> : <span className="chip">Opens at stage {type.opensAtStage}</span>}
                      {type.tasks > 0 ? <span className="chip">{type.tasks} tasks of its own</span> : <span className="chip">No module yet</span>}
                    </p>
                    <h3>
                      <Link href={`/operations/types/${type.key}${suffix}`}>{type.name}</Link>
                    </h3>
                    {type.aim ? <p className="role-card-summary">{type.aim}</p> : null}
                  </li>
                ))}
            </ul>
          </div>
        ))}
      </section>

      <section className="wrap band" aria-labelledby="situations">
        <h2 id="situations">
          <strong>Situations</strong>
        </h2>
        <p className="intro">A situation can land on any type of operation. Each has a drill: who calls it on the net, who owns it, and who does what until it is over.</p>
        <ul className="role-cards">
          {matrix.situations.map((situation) => (
            <li className="role-card" key={situation.slug}>
              <p className="role-card-chips">
                <span className="chip">{situation.tasks === 1 ? "1 task" : `${situation.tasks} tasks`}</span>
              </p>
              <h3>
                <Link href={`/operations/situations/${situation.slug}${suffix}`}>{situation.name}</Link>
              </h3>
              {situation.whatYouSee ? <p className="role-card-summary">{situation.whatYouSee}</p> : null}
            </li>
          ))}
        </ul>
      </section>

      <section className="wrap band band-last" aria-labelledby="spine">
        <h2 id="spine">
          The <strong>spine</strong>
        </h2>
        <p className="intro">
          The {shown.length} tasks every operation shares, in the order a night runs. {stageLine(stage, matrix.stage)}
        </p>
        <StagePicker href="/operations/matrix" shown={stage} fleetStage={matrix.stage} />
        <TaskTable lookup={matrix.lookup} tasks={shown} stage={stage} label="The spine" />
      </section>
    </>
  );
}
