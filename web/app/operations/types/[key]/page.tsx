import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { Suspense } from "react";
import { Icon } from "@/components/Icon";
import { outsideMatrix } from "@/components/matrix/Outside";
import { StagePicker, TaskTable, stageLine } from "@/components/matrix/TaskTable";
import { PageHead } from "@/components/PageHead";
import { getMatrix, shownStage } from "@/lib/matrix";

export const metadata: Metadata = {
  title: "Type of operation",
  robots: { index: false, follow: false },
};

const title = (
  <>
    Type of <strong>operation</strong>
  </>
);
const planning = { planned: "Planned", reactive: "Reactive", either: "Reactive or planned" };

type Props = PageProps<"/operations/types/[key]"> & { searchParams: Promise<{ stage?: string }> };

export default function TypePage({ params, searchParams }: Props) {
  return (
    <Suspense fallback={<PageHead picture="operations" slim title={title} lead="Reading the type." />}>
      <Type params={params} searchParams={searchParams} />
    </Suspense>
  );
}

async function Type({ params, searchParams }: Props) {
  const [result, { key }, query] = await Promise.all([getMatrix(), params, searchParams]);
  const found = outsideMatrix(result, title);
  if ("page" in found) return found.page;
  const { matrix } = found;
  const type = matrix.types.find((entry) => entry.key === key);
  if (!type) notFound();
  const stage = shownStage(query.stage, matrix.stage);
  const suffix = stage === Math.min(matrix.stage, 4) ? "" : `?stage=${stage}`;
  const own = matrix.tasks.filter((task) => task.typeKey === type.key);
  const open = type.opensAtStage <= matrix.stage;

  return (
    <>
      <PageHead
        picture="operations"
        slim
        before={
          <p className="back">
            <Link href={`/operations/matrix${suffix}`}>Who does what</Link>
          </p>
        }
        title={<strong>{type.name}</strong>}
        lead={type.aim || "A type of operation."}
      >
        <p className="chips">
          {open ? <span className="chip chip-on">Runs now</span> : <span className="chip">Opens at stage {type.opensAtStage}</span>}
          {type.family ? <span className="chip">{type.family}</span> : null}
        </p>
      </PageHead>

      <section className="wrap band" aria-labelledby="brief">
        <h2 id="brief">
          The type in <strong>brief</strong>
        </h2>
        <dl className="facts">
          <div>
            <dt>Opens</dt>
            <dd>
              {open ? "Runs now" : `At stage ${type.opensAtStage}`}
              <span className="aside">The fleet is at stage {matrix.stage}</span>
            </dd>
          </div>
          <div>
            <dt>Needs</dt>
            <dd>{type.needs || "Nothing more than its force"}</dd>
          </div>
          <div>
            <dt>Minimum force</dt>
            <dd>
              {type.minimumForce || "Not set"}
              <span className="aside">The least it can sail with</span>
            </dd>
          </div>
          <div>
            <dt>Typical force</dt>
            <dd>
              {type.typicalForce || "Not set"}
              <span className="aside">What it is planned around</span>
            </dd>
          </div>
          <div>
            <dt>Planned or reactive</dt>
            <dd>{planning[type.planning]}</dd>
          </div>
          <div>
            <dt>Contact</dt>
            <dd>{type.contact || "Not set"}</dd>
          </div>
        </dl>
        {type.notes ? <p className="after-facts">{type.notes}.</p> : null}
      </section>

      <section className="wrap band band-last" aria-labelledby="module">
        <h2 id="module">
          Its own <strong>tasks</strong>
        </h2>
        {own.length === 0 ? (
          <p className="intro">
            This type has no tasks of its own yet, and runs on <Link href={`/operations/matrix${suffix}#spine`}>the spine</Link> alone. It gets its module when it opens.
          </p>
        ) : (
          <>
            <p className="intro">
              What a {type.name.toLowerCase()} adds to <Link href={`/operations/matrix${suffix}#spine`}>the spine every operation shares</Link>.{" "}
              {type.opensAtStage > stage ? `The type opens at stage ${type.opensAtStage}, so these are shown as they will stand then.` : stageLine(stage, matrix.stage)}
            </p>
            <StagePicker href={`/operations/types/${type.key}`} shown={stage} fleetStage={matrix.stage} />
            <TaskTable lookup={matrix.lookup} tasks={own} stage={Math.max(stage, Math.min(type.opensAtStage, 4))} label={type.name} />
          </>
        )}
      </section>

      <Link className="back-bar" href={`/operations/matrix${suffix}`}>
        <Icon name="arrow" size={22} className="flip" />
        <strong>Back to who does what</strong>
        <span>Every type, every situation and the spine</span>
      </Link>
    </>
  );
}
