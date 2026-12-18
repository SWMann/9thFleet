import type { Metadata } from "next";
import { Suspense, type ReactNode } from "react";
import "@fontsource/barlow-semi-condensed/latin-500.css";
import "@fontsource/barlow-semi-condensed/latin-600.css";
import "@fontsource/barlow-semi-condensed/latin-700.css";
import "@fontsource/ibm-plex-sans/latin-400.css";
import "@fontsource/ibm-plex-sans/latin-400-italic.css";
import "@fontsource/ibm-plex-sans/latin-500.css";
import "@fontsource/ibm-plex-sans/latin-600.css";
import "@fontsource/ibm-plex-mono/latin-400.css";
import "@fontsource/ibm-plex-mono/latin-500.css";
import "./globals.css";
import { DocStrip } from "@/components/DocStrip";
import { SiteFooter } from "@/components/SiteFooter";
import { SiteHeader } from "@/components/SiteHeader";
import { VisitBeacon } from "@/components/VisitBeacon";
import { indexable, site, siteUrl } from "@/lib/site";

export const metadata: Metadata = {
  title: { default: site.name, template: `%s | ${site.name}` },
  metadataBase: new URL(siteUrl),
  description: site.description,
  // What a link to the site looks like when it is shared. The picture is app/opengraph-image.tsx.
  openGraph: { type: "website", siteName: site.name, title: site.name, description: site.description, locale: "en_GB" },
  twitter: { card: "summary_large_image", title: site.name, description: site.description },
  robots: indexable ? undefined : { index: false, follow: false },
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en-GB">
      <body>
        <a className="skip" href="#content">
          Skip to the content
        </a>
        <SiteHeader />
        <Suspense fallback={null}>
          <DocStrip />
        </Suspense>
        <main id="content">{children}</main>
        <SiteFooter />
        <Suspense fallback={null}>
          <VisitBeacon />
        </Suspense>
      </body>
    </html>
  );
}
