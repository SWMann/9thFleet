import { ImageResponse } from "next/og";
import { site } from "@/lib/site";

/** The picture shown when a link to the site is shared: the fleet's name, formation and motto. */
export const alt = `${site.name}. ${site.formation}. ${site.motto}.`;
export const size = { width: 1200, height: 630 };
export const contentType = "image/png";

export default function ShareImage() {
  return new ImageResponse(
    <div
      style={{
        width: "100%",
        height: "100%",
        display: "flex",
        flexDirection: "column",
        justifyContent: "center",
        padding: "0 96px",
        background: "linear-gradient(135deg, #0b111d 0%, #17202f 100%)",
        color: "#e8ecf2",
      }}
    >
      <div style={{ display: "flex", fontSize: 30, letterSpacing: 8, textTransform: "uppercase", color: "#d8b872" }}>
        {site.formation}
      </div>
      <div style={{ display: "flex", fontSize: 112, fontWeight: 700, marginTop: 12 }}>{site.name}</div>
      <div style={{ display: "flex", width: 160, height: 6, background: "#c8a45a", margin: "28px 0" }} />
      <div style={{ display: "flex", fontSize: 44, color: "#c3cad6" }}>{site.motto}</div>
      <div style={{ display: "flex", fontSize: 28, color: "#aeb7c6", marginTop: 36, maxWidth: 900 }}>
        A Star Citizen organisation that crews UEE Navy ships properly.
      </div>
    </div>,
    size,
  );
}
