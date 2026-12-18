import Link from "next/link";
import { Suspense } from "react";
import { Clock } from "@/components/Clock";
import { Crest } from "@/components/Crest";
import { DaysUntil } from "@/components/DaysUntil";
import { Credit, Picture } from "@/components/Picture";
import type { ChartUnit } from "@/lib/front-count";
import { getFrontFigures, type FrontFigures } from "@/lib/front";
import { site } from "@/lib/site";

/** The fleet on one sheet: a label and its value, as a fact sheet sets them out. */
const sheet: { label: string; value: string }[] = [
  { label: "Service", value: "UEE Navy. The Army opens at stage 3 and the Marines at stage 4." },
  { label: "Formation", value: `${site.formation}, under one chain of command` },
  { label: "Area", value: "Stanton" },
  { label: "Flagship", value: site.flagship },
  { label: "Task", value: "Anti-piracy, and the protection of UEE systems" },
  { label: "Duty", value: "Two fixed two-hour evenings a week, in UK time" },
  { label: "Voice", value: "British voice procedure, on the fleet's own voice app" },
  { label: "Rank", value: "Every post carries a band of ranks. You rise within it, and move up by earning the next post." },
];

const character: { term: string; detail: string }[] = [
  {
    term: "A naval unit, run like one",
    detail: `${site.formation} sails from Stanton under one chain of command. You hold a post on a ship.`,
  },
  {
    term: "Correct radio procedure",
    detail: "Operations run on radio nets with British voice procedure, on the fleet's own voice app.",
  },
  {
    term: "Correct before fast",
    detail: "We muster, check radios and brief before every operation. If that means waiting, we wait.",
  },
  {
    term: "Rank you earn",
    detail:
      "Every post carries a band of ranks. You are promoted within the band for doing the job well, and you move up a rung by earning the next post.",
  },
  {
    term: "Trained before your first operation",
    detail:
      "About two and a half hours of interview and training take you from your application to your first operation.",
  },
  {
    term: "Friendly off duty",
    detail: "Ranks and callsigns are for operations and training. Everywhere else, people are themselves.",
  },
];

const route: { step: string; detail: string; time: string }[] = [
  { step: "Apply", detail: `On this site, from ${site.recruitmentOpens}. Four short questions.`, time: "" },
  { step: "Interview", detail: "A short conversation by voice.", time: "15 min" },
  { step: "Induction", detail: "The values, the conduct rules, how operations run, and the voice app.", time: "30 min" },
  { step: "Common training", detail: "Voice procedure, muster and the casualty drill.", time: "45 min" },
  { step: "Branch training", detail: "For the Navy: ship stations, emergency drills, turrets and damage control.", time: "60 min" },
  { step: "First operation", detail: "You join as an auxiliary. After your first, you are a full member.", time: "1 night" },
];

const work: { term: string; detail: string }[] = [
  { term: "Patrol", detail: "A ship or a task group holds a sector and reports what it finds." },
  { term: "Quick reaction", detail: "We answer piracy reports sent in by other players." },
  {
    term: "Strike",
    detail: "A planned operation against a declared hostile organisation, once the fleet has grown to a task force.",
  },
  { term: "Training", detail: "Ship drills, gunnery, and launch and recovery, every week." },
];

const two = (n: number) => String(n).padStart(2, "0");

/** The stage and the posts open: the two figures that change as the fleet grows. */
function Figures({ figures }: { figures: FrontFigures }) {
  return (
    <>
      <div>
        <dt>Fleet stage</dt>
        <dd>
          {figures.stage}
          <span className="readout-of"> / 4</span>
        </dd>
      </div>
      <div>
        <dt>Posts open now</dt>
        <dd>{figures.postsOpen}</dd>
      </div>
    </>
  );
}

/** Read from the records when the page is asked for, so nobody has to change them by hand when a stage opens. */
async function LiveFigures() {
  return <Figures figures={await getFrontFigures()} />;
}

function Unit({ unit }: { unit: ChartUnit }) {
  return (
    <li>
      <div className="oob-unit">
        <span className="oob-kind">{unit.kind}</span>
        <span className="oob-name">{unit.name}</span>
        {unit.posts > 0 ? (
          <span className="oob-posts">
            {unit.posts} {unit.posts === 1 ? "post" : "posts"}
          </span>
        ) : null}
      </div>
      {unit.under.length > 0 ? (
        <ul>
          {unit.under.map((under) => (
            <Unit unit={under} key={under.id} />
          ))}
        </ul>
      ) : null}
    </li>
  );
}

/** The units open now, drawn as a chart from the records. Nothing is shown if the records cannot be read. */
async function Chart() {
  const { stage, chart } = await getFrontFigures();
  if (!chart || chart.length === 0) return null;
  return (
    <section className="oob-band" aria-labelledby="h-oob">
      <div className="wrap">
        <div className="oob-head">
          <h2 id="h-oob" className="title">
            Order of battle
          </h2>
          <p>
            The units open at stage {stage} of four, with the posts in each. The fleet opens more as it grows, and who
            holds each post is shown to serving members.
          </p>
        </div>
        <ul className="oob">
          {chart.map((unit) => (
            <Unit unit={unit} key={unit.id} />
          ))}
        </ul>
        <p className="oob-more">
          <Link href="/roles">The roles in each area</Link>
          <Link href="/ranks">Ranks and structure</Link>
        </p>
      </div>
    </section>
  );
}

export default function FrontPage() {
  return (
    <>
      <section className="hero" aria-labelledby="hail">
        <div className="hero-pic">
          <Picture name="hero" eager className="picture-drift" credit={false} />
        </div>
        <div className="hero-shade" aria-hidden="true" />
        <div className="wrap hero-grid">
          <div className="hero-block rise">
            <p className="hero-unit">UEE Navy · {site.formation} · Stanton</p>
            <div className="hero-name">
              <Crest className="hero-crest" />
              <h1 id="hail">{site.name}</h1>
            </div>
            <p className="hero-motto">{site.motto}.</p>
            <p className="hero-lede">
              An anti-piracy formation of the UEE Navy. Every member holds a post, every operation has orders, and
              nothing steps off until the checks are done.
            </p>
            <p className="actions hero-actions">
              <Link className="button button-big" href="/standards">
                Read the standards
              </Link>
              <Link className="button button-dark button-big" href="/joining">
                How joining works
              </Link>
            </p>
          </div>
          <div className="readout rise">
            <p className="readout-head">
              <span>Fleet status</span>
              <Clock />
            </p>
            <dl>
              <div>
                <dt>Recruitment opens</dt>
                <dd>06 Feb 2027</dd>
              </div>
              <DaysUntil at={site.recruitmentOpensAt} label="Days to recruitment" />
              <Suspense fallback={<Figures figures={{ stage: site.stage, postsOpen: site.postsOpen }} />}>
                <LiveFigures />
              </Suspense>
              <div>
                <dt>Flagship</dt>
                <dd>{site.flagship}</dd>
              </div>
              <div>
                <dt>Duty nights</dt>
                <dd>2 a week</dd>
              </div>
              <div>
                <dt>Training to join</dt>
                <dd>2 h 30 min</dd>
              </div>
            </dl>
          </div>
        </div>
        <Credit name="hero" corner="bottom-right" />
      </section>

      <section id="intro" className="split" aria-labelledby="h-intro">
        <div className="split-text">
          <h2 id="h-intro" className="title">
            The formation
          </h2>
          <p>
            The 9th Fleet is a UEE Navy formation in Stanton. Its job is anti-piracy and the protection of UEE systems.
          </p>
          <dl className="sheet">
            {sheet.map((row) => (
              <div key={row.label}>
                <dt>{row.label}</dt>
                <dd>{row.value}</dd>
              </div>
            ))}
          </dl>
        </div>
        <div className="split-pic framed">
          <Picture name="intro" sizes="(max-width: 960px) 100vw, 50vw" />
        </div>
      </section>

      <section className="over" aria-labelledby="h-why">
        <Picture name="why" />
        <div className="over-shade" aria-hidden="true" />
        <div className="wrap">
          <div className="over-head">
            <h2 id="h-why" className="title">
              How the fleet works
            </h2>
            <p>
              We crew UEE Navy ships properly: one chain of command, correct radio procedure, and operations that start
              when the checks are done.
            </p>
          </div>
          <ol className="principles">
            {character.map((item, index) => (
              <li key={item.term}>
                <span className="principle-no" aria-hidden="true">
                  {two(index + 1)}
                </span>
                <h3>{item.term}</h3>
                <p>{item.detail}</p>
              </li>
            ))}
          </ol>
        </div>
      </section>

      <section className="hail" aria-label="The fleet's hail">
        <Picture name="hail" />
        <div className="wrap">
          <p className="hail-meta">
            <span>Net 1</span>
            <span>All stations</span>
            <Clock />
          </p>
          <p className="hail-words">
            Hello all stations, this is <em>9th Fleet</em>. Over.
          </p>
        </div>
      </section>

      <section className="steps-band" aria-labelledby="h-route">
        <div className="wrap">
          <h2 id="h-route" className="title">
            How joining works
          </h2>
          <table className="route">
            <thead>
              <tr>
                <th scope="col">Step</th>
                <th scope="col">What happens</th>
                <th scope="col">Time</th>
              </tr>
            </thead>
            <tbody>
              {route.map((item, index) => (
                <tr key={item.step}>
                  <td className="route-no">{two(index + 1)}</td>
                  <td>
                    <strong>{item.step}</strong> {item.detail}
                  </td>
                  <td className="route-time">{item.time || "\u2014"}</td>
                </tr>
              ))}
            </tbody>
          </table>
          <p className="route-more">
            <Link href="/joining">The whole route in</Link>
          </p>
        </div>
      </section>

      <Suspense fallback={null}>
        <Chart />
      </Suspense>

      <section className="split split-reverse" aria-labelledby="h-work">
        <div className="split-text">
          <h2 id="h-work" className="title">
            What we do
          </h2>
          <p>The fleet&apos;s job is to keep UEE space safe from piracy.</p>
          <ol className="coded">
            {work.map((item, index) => (
              <li key={item.term}>
                <span className="coded-no" aria-hidden="true">
                  {two(index + 1)}
                </span>
                <span>
                  <strong>{item.term}.</strong> {item.detail}
                </span>
              </li>
            ))}
          </ol>
          <p className="small">
            We engage declared hostile organisations, known pirates on evidence, and wanted players who refuse a
            challenge. Against everyone else we fire only in self-defence.
          </p>
          <p className="small">
            Attacked by pirates? <Link href="/piracy">Report it to the fleet</Link>. You do not need to be a member.
          </p>
        </div>
        <div className="split-pic framed">
          <Picture name="work" sizes="(max-width: 960px) 100vw, 50vw" credit="top-left" />
        </div>
      </section>

      <section className="cta" aria-labelledby="h-next">
        <Picture name="apply" />
        <div className="wrap">
          <div className="cta-words">
            <h2 id="h-next" className="title">
              Before you apply
            </h2>
            <p>Read what the fleet expects of its members, then how joining works.</p>
          </div>
          <div className="cta-act">
            <Link className="button" href="/standards">
              Read the standards
            </Link>
            <span>Recruitment opens {site.recruitmentOpens}</span>
          </div>
        </div>
      </section>
    </>
  );
}
