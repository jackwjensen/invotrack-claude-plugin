# InvoTrack til Claude Code

Mål din arbejdstid og dit AI-forbrug i Claude Code — og fakturér det fra
[InvoTrack](https://invotrack.dk).

## Sådan virker det

Når en session begynder, spørger Claude, hvilken opgave arbejdet hører til, og noterer mappens
opgaver i mappens `CLAUDE.local.md` — kun på din computer. Næste gang tilbyder Claude den senest
brugte opgave først, så et rigtigt gæt kun kræver et ja. InvoTrack måler, hvor længe du selv arbejder, og hvor meget AI Claude
bruger, og Claude giver en kort beskrivelse af arbejdet. Kun de beskeder, du selv skriver, tæller
som din tid — ikke dem, Claude Code selv sender ind i en session, når en anden session melder
tilbage, eller en baggrundsopgave bliver færdig. Med ét klik bliver det til
tidsregistreringer og AI-forbrug på opgaven, klar til faktura.

Indtil sessionen har en opgave — eller er markeret som ikke registreret — minder InvoTrack Claude
om det ved hver besked, så spørgsmålet ikke bliver glemt. En planlagt opgave, hvor ingen kan svare,
følger den faste besked i opgavens egen vejledning (fx `InvoTrack: registrér ikke`); uden en fast
besked vælger Claude ingenting, og du placerer sessionen i InvoTrack bagefter.

## Kun metadata forlader din computer

InvoTrack modtager tidspunkter, session, tokenantal, den korte beskrivelse af arbejdet, og mappens
projekt med en kort beskrivelse af sessionen, som Claude skriver med sine egne ord. For hver besked
desuden navnet på den slags besked, når den begynder med et mærke som `<task-notification>` — så
InvoTrack kan skelne dine beskeder fra Claude Codes egne. Aldrig det, du skriver til Claude, Claudes
svar, dine filer eller hvor de ligger.

## Installation

Log ind på InvoTrack, gå til **Mine AI-enheder → Tilføj enhed**, og følg vejledningen. AI-registrering
skal først slås til af en administrator i din organisation.

Udvidelsen opdaterer sig selv: vejledningen slår automatisk opdatering til for denne markedsplads
(`"autoUpdate": true` under `extraKnownMarketplaces` i `~/.claude/settings.json`) og følger grenen
`release` — ikke `main`.

## Sikkerhed

- Enhedsnøglen gemmes som en følsom indstilling i Claude Codes egen nøglebutik, ikke i
  `settings.json`. Hooks giver den til `curl` via stdin, så den aldrig står på en kommandolinje.
- Nøglen sendes kun til en `https://`-adresse; `http://` kun til denne computer (`localhost`,
  `127.0.0.1`, `[::1]`) under udvikling.
- Claude Code lægger et hooks svar ind i Claudes kontekst. Udvidelsen sender kun et svar videre,
  der har form som InvoTracks eget (et hook-svar for netop den hændelse, eller `{}`); alt andet
  kasseres.
- Hooks ligger i `plugins/invotrack/hooks/invotrack.sh`. `.gitattributes` holder dem på LF, så de
  også kører i Git Bash på Windows.

## Udgiv en ny version

Alle installationer opdaterer automatisk fra grenen `release`, så en ændring dér kører på alle
brugeres computere. Derfor:

1. Arbejd på en gren, og flet til `main`.
2. Hæv `version` i både `plugins/invotrack/.claude-plugin/plugin.json` og
   `.claude-plugin/marketplace.json` — Claude Code henter kun en ny kopi, når versionen skifter.
3. Sæt et tag `vX.Y.Z` på commit'en, og flyt `release` frem til den (`git push origin vX.Y.Z` og
   `git push origin <commit>:release`).

`main` og `release` skal være beskyttet på GitHub af et regelsæt (ingen force-push, ingen
sletning), og kontoen med skriveadgang skal have totrinsbekræftelse. Installationer fra
før 1.3.1 følger stadig `main`, indtil brugeren indsætter vejledningen igen.

## Krav

- Claude Code og en InvoTrack-konto.
- På Windows: Git for Windows.

---

[invotrack.dk](https://invotrack.dk) ·
[Vejledning](https://invotrack.dk/dokumentation/ai-registrering) ·
Udviklet af [Allegro IT ApS](https://allegroit.dk) · kontakt@allegroit.dk
