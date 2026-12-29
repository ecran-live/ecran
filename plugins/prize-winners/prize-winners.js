// ==ecran-plugin==
// {
//   "name": "prize-winners",
//   "version": "1",
//   "kinds": ["rows"],
//   "hosts": ["query-next.wikidata.org", "query.wikidata.org"]
// }
// ==/ecran-plugin==

// Four rows of films that won a prize, the newest first, from Wikidata's
// query service. What Wikidata holds is in the public domain (CC0).

const PRIZES = [
  { id: 'best-picture', name: 'Best Picture winners', item: 'Q102427' },
  { id: 'palme-d-or', name: "Palme d'Or winners", item: 'Q179808' },
  { id: 'golden-bear', name: 'Golden Bear winners', item: 'Q154590' },
  { id: 'golden-lion', name: 'Golden Lion winners', item: 'Q209459' },
];

// The same service under two names: the first that answers is taken.
const HOSTS = ['query-next.wikidata.org', 'query.wikidata.org'];

// One line of the answer is one film of one prize. What the query minds:
// - a prize is recorded on the people who were handed it too, and P345 holds
//   a person's id (nm...) as readily as a film's: only an id with tt is taken;
// - a film has a release date in every country: grouped, the earliest year;
// - a name that is the same in every language stands under "mul", not "en";
// - the year a prize was given (P585) is missing from some.
const QUERY = `SELECT ?prize ?film (SAMPLE(?id) AS ?imdb) (MIN(?released) AS ?year) (MAX(?given) AS ?won) (SAMPLE(?label) AS ?name) WHERE {
  VALUES ?prize { ${PRIZES.map((prize) => `wd:${prize.item}`).join(' ')} }
  ?film p:P166 ?award . ?award ps:P166 ?prize .
  ?film wdt:P345 ?id . FILTER(STRSTARTS(?id, "tt"))
  OPTIONAL { ?award pq:P585 ?when . BIND(YEAR(?when) AS ?given) }
  OPTIONAL { ?film wdt:P577 ?date . BIND(YEAR(?date) AS ?released) }
  OPTIONAL { ?film rdfs:label ?label . FILTER(LANG(?label) IN ("en", "mul")) }
} GROUP BY ?prize ?film`;

export async function rows(_ask, host) {
  const lines = await answered(host);
  const all = PRIZES.map((prize) => ({
    id: prize.id,
    name: prize.name,
    titles: lines
      .filter((line) => line.prize.value.endsWith(`/${prize.item}`))
      .filter((line) => /^tt[0-9]{7,10}$/.test(line.imdb.value))
      .sort((a, b) => when(b) - when(a))
      .slice(0, 100)
      .map(title),
  }));
  return { rows: all.filter((row) => row.titles.length > 0) };
}

// The lines of the first host that answers with any, or an error that says
// what each host said: the server then keeps what it was last given.
async function answered(host) {
  const said = [];
  for (const name of HOSTS) {
    try {
      const answer = await host.fetch(`https://${name}/sparql?format=json&query=${encodeURIComponent(QUERY)}`);
      if (answer.ok) {
        const lines = (await answer.json()).results.bindings;
        if (lines.length > 0) return lines;
      }
      said.push(`${name} answered ${answer.status}${answer.ok ? ' and an empty list' : ''}`);
    } catch (why) {
      said.push(`${name}: ${why.message}`);
    }
  }
  throw new Error(`Wikidata gave no list. ${said.join('; ')}`);
}

// The year a line is ordered by: the year of the prize, or the film's own.
function when(line) {
  return Number((line.won ?? line.year)?.value ?? 0);
}

// A title needs its kind and its IMDb id; its name and its year are words to
// draw it by, given where they are what a row takes.
function title(line) {
  const made = { kind: 'movie', ids: { imdb: line.imdb.value } };
  const name = line.name?.value;
  if (name && name.length <= 200) made.name = name;
  const year = Number(line.year?.value);
  if (year >= 1870 && year <= 2999) made.year = year;
  return made;
}
