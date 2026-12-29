package box

// prelude is run in a box before the file. It gives the file the one thing
// it is handed, host.fetch, and gives the child four names to steer an ask
// by. Nothing here is a wall: a file can replace every one of these names and
// every object they use, and what they then say is the file's own text.
// The child reads the first character of what __turn says and nothing else
// of its form.
//
//	__start(text)             the ask begins: the file, read as a module
//	                          before this, is asked for by its name and so
//	                          run, and the rows it exports is called with
//	                          (ask, host)
//	__turn()                  "O" and the answer, "E" and what went wrong,
//	                          "Q" and the next address wanted, or "W": it
//	                          waits for nothing and has not answered
//	__settle(status, body)    the oldest fetch that waits came back
//	__refuse(words)           the oldest fetch that waits was not made
const prelude = `"use strict";
(() => {
  const wanted = [], waiting = [];
  let said = null;
  const words = (error) => {
    try {
      return String(error && error.stack ? error + "\n" + error.stack : error);
    } catch (e) {
      return "it threw something that cannot be said as text";
    }
  };
  const host = Object.freeze({
    fetch(address) {
      return new Promise((resolve, reject) => {
        wanted.push(String(address));
        waiting.push([resolve, reject]);
      });
    },
  });
  globalThis.__start = (text) => {
    import("file").then((file) => {
      if (typeof file.rows !== "function") throw new TypeError("the file exports no function named rows: it is a module, and has to say export async function rows(ask, host)");
      return file.rows(JSON.parse(text), host);
    }).then((answer) => {
      const json = JSON.stringify(answer);
      if (typeof json !== "string") throw new TypeError("rows answered what cannot be written as JSON");
      said = "O" + json;
    }).then(undefined, (error) => { said = "E" + words(error); });
  };
  globalThis.__turn = () => {
    if (said !== null) return said;
    if (wanted.length > 0) return "Q" + wanted.shift();
    return "W";
  };
  globalThis.__settle = (status, body) => {
    const ends = waiting.shift();
    if (ends) ends[0](Object.freeze({
      status,
      ok: status >= 200 && status < 300,
      text: async () => body,
      json: async () => JSON.parse(body),
    }));
  };
  globalThis.__refuse = (why) => {
    const ends = waiting.shift();
    if (ends) ends[1](new Error(why));
  };
})();
`
