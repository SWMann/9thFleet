import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { Suspense } from "react";
import { Icon } from "@/components/Icon";
import { outsideMatrix } from "@/components/matrix/Outside";
import { HolderLink, StagePicker, TaskTable, stageLine } from "@/components/matrix/TaskTable";
import { PageHead } from "@/components/PageHead";
import { getMatrix, shownStage } from "@/lib/matrix";
import { holderAt, holderName, taskStage } from "@/lib/matrix-rules";

export const metadata: Metadata = {
  title: "Situation",
  robots: { index: false, follow: false },
};

const title = <strong>Situation</strong>;

type Props = PageProps<"/operations/situations/[slug]"> & { searchParams: Promise<{ stage?: string }> };

export default function SituationPage({ params, searchParams }: Props) {
  return (
    <Suspense fallback={<PageHead picture="operations" slim title={title} lead="Reading the drill." />}>
      <Drill params={params} searchParams={searchParams} />
    </Suspense>
  );
}

async function Drill({ params, searchParams }: Props) {
  const [result, { slug }, query] = await Promise.all([getMatrix(), params, searchParams]);
  const found = outsideMatrix(result, title);
  if ("page" in found) return found.page;
  const { matrix } = found;
  const situation = matrix.situations.find((entry) => entry.slug === slug);
  if (!situation) notFound();
  const stage = shownStage(query.stage, matrix.stage);
  const suffix = stage === Math.min(matrix.stage, 4) ? "" : `?stage=${stage}`;
  const drill = matrix.tasks.filter((task) => task.situationSlug === situation.slug);
  const shown = drill.filter((task) => taskStage(task, () => 1) <= stage);
  const later = drill.length - shown.length;

  /** One of the situation's two roles, as held at the stage shown. */
  const who = (roleId: string | null) => {
    if (!roleId) return "Not set";
    const named = { roleId, specialityId: null };
    const held = holderAt(matrix.lookup, named, stage);
    if (!held) return <span className="muted">Nobody yet</span>;
    return (
      <>
        <HolderLink lookup={matrix.lookup} holder={held} />
        {held.roleId === roleId ? null : <span className="aside">For the {holderName(matrix.lookup, named)}</span>}
      </>
    );
  };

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
        title={<strong>{situation.name}</strong>}
        lead={situation.whatYouSee || "A situation that can land on any operation."}
      />

      <section className="wrap band" aria-labelledby="brief">
        <h2 id="brief">
          The situation in <strong>brief</strong>
        </h2>
        <dl className="facts">
          <div>
            <dt>What you see</dt>
            <dd>{situation.whatYouSee || "Not written yet"}</dd>
          </div>
          <div>
            <dt>Who calls it on the net</dt>
            <dd>{who(situation.calledBy)}</dd>
          </div>
          <div>
            <dt>Who owns it</dt>
            <dd>
              {who(situation.ownedBy)}
              <span className="aside">Runs the drill until it is over</span>
            </dd>
          </div>
        </dl>
        {situation.notes ? <p className="after-facts">{situation.notes}.</p> : null}
      </section>

      <section className="wrap band band-last" aria-labelledby="drill">
        <h2 id="drill">
          The <strong>drill</strong>
        </h2>
        <p className="intro">
          {stageLine(stage, matrix.stage)}
          {later > 0 ? ` ${later === 1 ? "One more task arises" : `${later} more tasks arise`} at a later stage.` : ""}
        </p>
        <StagePicker href={`/operations/situations/${situation.slug}`} shown={stage} fleetStage={matrix.stage} />
        <TaskTable lookup={matrix.lookup} tasks={shown} stage={stage} label={`${situation.name} drill`} phased={false} />
      </section>

      <Link className="back-bar" href={`/operations/matrix${suffix}`}>
        <Icon name="arrow" size={22} className="flip" />
        <strong>Back to who does what</strong>
        <span>Every type, every situation and the spine</span>
      </Link>
    </>
  );
}
