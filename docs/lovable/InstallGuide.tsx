/**
 * Klistra in i Lovable-projektet som components/InstallGuide.tsx
 * Sektionen visas under nedladdningsknappen — för osignerad distribution.
 */

const steps = [
  {
    number: "1",
    title: "Ladda ner",
    description:
      "Klicka på knappen ovan. Notchy laddas ner som en .dmg-fil till mappen Hämtade filer.",
  },
  {
    number: "2",
    title: "Öppna DMG-filen",
    description:
      "Dubbelklicka på Notchy.dmg. Om macOS varnar att filen inte kan verifieras — det är normalt. Gå vidare till steg 3.",
  },
  {
    number: "3",
    title: "Tillåt appen (första gången)",
    description:
      "Om du får meddelandet att appen inte kan öppnas: gå till Systeminställningar → Integritet och säkerhet → klicka Öppna ändå. Alternativt: högerklicka på Notchy.app → Öppna → Öppna.",
  },
  {
    number: "4",
    title: "Dra till Applications",
    description:
      "Dra Notchy-ikonen till mappen Applications i DMG-fönstret. Starta sedan appen från Launchpad eller Spotlight (⌘Space → Notchy).",
  },
  {
    number: "5",
    title: "Ge behörigheter",
    description:
      "Notchy frågar om tillgång till Apple Music/Spotify, plats (väder) och kalender vid behov. Tillåt det för full funktion.",
  },
];

const faq = [
  {
    q: "Varför säger Mac att appen inte kan verifieras?",
    a: "Notchy distribueras direkt via vår hemsida — inte via App Store. macOS varnar för alla appar utan Apples betalda utvecklarlicens. Appen är säker att använda; följ installationsstegen ovan.",
  },
  {
    q: "Behöver jag App Store?",
    a: "Nej. Notchy installeras som vilken Mac-app som helst — ladda ner, dra till Applications, klart.",
  },
  {
    q: "Vilken Mac behöver jag?",
    a: "macOS 14 (Sonoma) eller senare. MacBook med notch ger bäst upplevelse, men appen fungerar på alla Mac-datorer.",
  },
  {
    q: "Kostar Notchy?",
    a: "Notchy är gratis att ladda ner och använda.",
  },
  {
    q: "Hur avinstallerar jag?",
    a: "Dra Notchy.app från mappen Applications till Papperskorgen.",
  },
];

export function InstallGuide() {
  return (
    <section id="install" className="mx-auto max-w-3xl px-6 py-20">
      <div className="text-center mb-12">
        <h2 className="text-3xl font-bold tracking-tight">
          Så installerar du Notchy
        </h2>
        <p className="mt-3 text-muted-foreground">
          Tar ungefär en minut. Ingen App Store behövs.
        </p>
      </div>

      <div className="space-y-4">
        {steps.map((step) => (
          <div
            key={step.number}
            className="flex gap-4 rounded-2xl border border-white/10 bg-white/5 p-5 backdrop-blur-sm"
          >
            <div className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-orange-500 text-sm font-bold text-white">
              {step.number}
            </div>
            <div>
              <h3 className="font-semibold">{step.title}</h3>
              <p className="mt-1 text-sm text-muted-foreground leading-relaxed">
                {step.description}
              </p>
            </div>
          </div>
        ))}
      </div>

      <div className="mt-6 rounded-2xl border border-amber-500/30 bg-amber-500/10 p-5">
        <p className="text-sm leading-relaxed">
          <strong className="text-amber-400">Tips:</strong> Ser du ingen knapp
          &quot;Öppna ändå&quot;? Högerklicka på{" "}
          <code className="rounded bg-black/30 px-1.5 py-0.5 text-xs">
            Notchy.app
          </code>{" "}
          → <strong>Öppna</strong> → <strong>Öppna</strong> i dialogrutan. Du
          behöver bara göra detta en gång.
        </p>
      </div>
    </section>
  );
}

export function InstallFAQ() {
  return (
    <section id="faq" className="mx-auto max-w-3xl px-6 py-20">
      <h2 className="text-3xl font-bold tracking-tight text-center mb-12">
        Vanliga frågor
      </h2>
      <div className="space-y-4">
        {faq.map((item) => (
          <details
            key={item.q}
            className="group rounded-2xl border border-white/10 bg-white/5 p-5 backdrop-blur-sm"
          >
            <summary className="cursor-pointer font-medium list-none flex justify-between items-center">
              {item.q}
              <span className="text-muted-foreground group-open:rotate-45 transition-transform text-xl">
                +
              </span>
            </summary>
            <p className="mt-3 text-sm text-muted-foreground leading-relaxed">
              {item.a}
            </p>
          </details>
        ))}
      </div>
    </section>
  );
}

export default InstallGuide;
