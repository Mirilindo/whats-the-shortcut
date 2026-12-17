// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// Offline test of package/contents/ui/dbusqueue.js (fake bus, fake clock):
// node tests/test_dbusqueue.js
const { createQueue } = require("../package/contents/ui/dbusqueue.js");

let failed = 0;
const check = (label, got, want) => {
    if (JSON.stringify(got) !== JSON.stringify(want)) {
        failed++; console.log(`FAILED  ${label}:\n  got      ${JSON.stringify(got)}\n  expected ${JSON.stringify(want)}`);
    }
};

// A fake bus: keeps what was sent; the test answers by hand.
function setup(options) {
    const bus = { sent: [], warnings: [], clock: 0, actives: 0 };
    bus.queue = createQueue(Object.assign({
        send: (msg, ok, err) => bus.sent.push({ msg, ok, err }),
        now: () => bus.clock,
        warn: m => bus.warnings.push(m),
        onActive: () => bus.actives++,
    }, options));
    bus.msg = (service, member) => ({ service: service || "org.kde.app", path: "/p", member: member || "Get" });
    return bus;
}

// Concurrency limit: only `limit` calls on the bus, the next one leaves when one ends.
{
    const bus = setup({ limit: 2 });
    const got = [];
    for (let i = 0; i < 5; i++) bus.queue.call(bus.msg(), v => got.push(v));
    check("limit: 2 sent", bus.sent.length, 2);
    bus.sent[0].ok("a");
    check("limit: answer frees a slot", bus.sent.length, 3);
    bus.sent[1].err("boom");
    check("limit: error frees a slot too", bus.sent.length, 4);
    check("limit: values (error = null)", got, ["a", null]);
    check("limit: busy", bus.queue.busy(), true);
    bus.sent[2].ok(1); bus.sent[3].ok(2); bus.sent[4].ok(3);
    check("limit: all done", got, ["a", null, 1, 2, 3]);
    check("limit: not busy", bus.queue.busy(), false);
    check("limit: onActive on each call", bus.actives, 5);
    check("limit: error logged", bus.warnings, ["org.kde.app /p Get: boom"]);
}

// Timeout: an unanswered call ends with null, the waiting calls to the same (hung)
// service end at once, the other services go on.
{
    const bus = setup({ limit: 1, timeout: 5000 });
    const got = [];
    bus.queue.call(bus.msg("org.kde.frozen"), v => got.push("f1:" + v));
    bus.queue.call(bus.msg("org.kde.frozen"), v => got.push("f2:" + v));
    bus.queue.call(bus.msg("org.kde.other"), v => got.push("o:" + v));
    bus.queue.call(bus.msg("org.kde.frozen"), v => got.push("f3:" + v));
    bus.clock = 4999;
    check("timeout: not yet", bus.queue.tick(), true);
    check("timeout: nothing ended yet", got, []);
    bus.clock = 5000;
    bus.queue.tick();
    check("timeout: frozen service given up", got, ["f1:null", "f2:null"]);
    check("timeout: other service sent", bus.sent.length, 2);
    check("timeout: sent to the other one", bus.sent[1].msg.service, "org.kde.other");
    bus.sent[1].ok("yes");
    check("timeout: rest of the frozen service at once", got, ["f1:null", "f2:null", "o:yes", "f3:null"]);
    check("timeout: not busy", bus.queue.busy(), false);
    bus.sent[0].ok("late");
    check("timeout: late answer ignored", got.length, 4);
    check("timeout: logged once", bus.warnings, ["org.kde.frozen /p Get: no answer after 5000 ms"]);
    // The timeout counts from the sending, not from the queuing.
    bus.queue.call(bus.msg("org.kde.other"), v => got.push("o2:" + v));
    bus.queue.call(bus.msg("org.kde.other"), v => got.push("o3:" + v));
    bus.clock = 9000;
    bus.sent[2].ok("x");                      // o3 sent at 9000
    bus.clock = 13999;
    bus.queue.tick();
    check("timeout: counted from sending", got.slice(4), ["o2:x"]);
    bus.clock = 14000;
    bus.queue.tick();
    check("timeout: then given up", got.slice(4), ["o2:x", "o3:null"]);
}

// wanted(): dropped when not wanted any more (stop asking pids once one is found).
{
    const bus = setup({ limit: 1 });
    let found = false;
    const got = [];
    for (let i = 0; i < 4; i++)
        bus.queue.call(bus.msg(), v => { got.push(v); if (v === "me") found = true; }, () => !found);
    bus.sent[0].ok("no");
    bus.sent[1].ok("me");
    check("wanted: the rest is not sent", bus.sent.length, 2);
    check("wanted: done not called for dropped", got, ["no", "me"]);
    check("wanted: not busy", bus.queue.busy(), false);
}

// cancel(): nothing more is called back, slots and dead services are freed.
{
    const bus = setup({ limit: 1, timeout: 100 });
    const got = [];
    bus.queue.call(bus.msg("org.kde.frozen"), v => got.push(v));
    bus.clock = 100; bus.queue.tick();        // org.kde.frozen is now dead
    bus.queue.call(bus.msg("org.kde.a"), v => got.push("old:" + v));
    bus.queue.call(bus.msg("org.kde.a"), v => got.push("old2:" + v));
    bus.queue.cancel();
    check("cancel: not busy", bus.queue.busy(), false);
    bus.sent[1].ok("late");
    check("cancel: late answer ignored", got, [null]);
    bus.queue.call(bus.msg("org.kde.frozen"), v => got.push("new:" + v));
    check("cancel: dead service forgotten, sent again", bus.sent.length, 3);
    bus.sent[2].ok("ok");
    check("cancel: new call answered", got, [null, "new:ok"]);
}

// A send() that throws fails that call only; a done() that throws does not stop the queue.
{
    const bus = setup({ limit: 1 });
    const got = [];
    let first = true;
    bus.queue = createQueue({
        send: (msg, ok) => { if (first) { first = false; throw new Error("no asyncCall"); } ok("fine"); },
        now: () => 0, warn: m => bus.warnings.push(m),
    });
    bus.queue.call(bus.msg(), v => got.push(v));
    bus.queue.call(bus.msg(), v => got.push(v));
    check("throw: values", got, [null, "fine"]);
    check("throw: logged", bus.warnings, ["org.kde.app /p Get: Error: no asyncCall"]);
    const bus2 = setup({ limit: 1 });
    try { bus2.queue.call(bus2.msg(), () => { throw new Error("bad callback"); }); } catch (e) { }
    bus2.queue.call(bus2.msg(), v => got.push("after:" + v));
    try { bus2.sent[0].ok(1); } catch (e) { }
    check("throw in done: next call still sent", bus2.sent.length, 2);
    check("throw in done: not stuck", bus2.queue.busy(), true);
    bus2.sent[1].ok(2);
    check("throw in done: next answered", got.slice(2), ["after:2"]);
}

// Cases below: proposed by review 7 (docs/reviews/7-file-dbus-nom-unique.md, 17/12).

// 1. A late error for a call already given up is not logged again (Qt's own 25 s timeout).
{
    const bus = setup({ limit: 1, timeout: 100 });
    bus.queue.call(bus.msg(), () => {});
    bus.clock = 100; bus.queue.tick();
    bus.sent[0].err("Did not receive a reply");
    check("late error: logged once (the timeout)", bus.warnings, ["org.kde.app /p Get: no answer after 100 ms"]);
    bus.queue.call(bus.msg("org.kde.b"), () => {});
    bus.queue.cancel();
    bus.sent[1].err("Did not receive a reply");
    check("late error after cancel: not logged", bus.warnings.length, 1);
}

// 2. A done() that throws in the "dead service" branch does not leave the others waiting.
{
    const bus = setup({ limit: 1, timeout: 100 });
    const got = [];
    bus.queue.call(bus.msg("org.kde.frozen"), () => {});
    bus.queue.call(bus.msg("org.kde.frozen"), () => { throw new Error("bad callback"); });
    bus.queue.call(bus.msg("org.kde.other"), v => got.push(v));
    bus.clock = 100;
    bus.queue.tick();
    check("dead + throw: next call sent", bus.sent.length, 2);
    bus.sent[1].ok("ok");
    check("dead + throw: next call answered", got, ["ok"]);
    check("dead + throw: not busy", bus.queue.busy(), false);
    check("dead + throw: logged", bus.warnings[1], "org.kde.frozen /p Get: Error: bad callback");
}

// 3. cancel() from a done() during tick(), two other calls timing out at the same tick.
{
    const bus = setup({ limit: 3, timeout: 100 });
    const got = [];
    bus.queue.call(bus.msg("org.kde.a"), v => { got.push("a:" + v); bus.queue.cancel(); });
    bus.queue.call(bus.msg("org.kde.b"), v => got.push("b:" + v));
    bus.queue.call(bus.msg("org.kde.c"), v => got.push("c:" + v));
    bus.queue.call(bus.msg("org.kde.d"), v => got.push("d:" + v));
    bus.clock = 100;
    check("cancel in tick: tick returns not busy", bus.queue.tick(), false);
    check("cancel in tick: no other done", got, ["a:null"]);
    check("cancel in tick: waiting one never sent", bus.sent.length, 3);
}

// 4. cancel() from a done() called at once inside pump() (send answers synchronously).
{
    const got = [];
    let queue;
    queue = createQueue({
        limit: 1,
        send: (msg, ok) => ok(msg.member),
        now: () => 0,
    });
    queue.call({ service: "s", path: "/", member: "first" }, v => { got.push(v); queue.cancel(); });
    check("cancel in sync done: nothing else queued", queue.busy(), false);
    queue.call({ service: "s", path: "/", member: "second" }, v => got.push(v));
    check("cancel in sync done: queue still works", got, ["first", "second"]);
    // Calls already waiting when a synchronous answer cancels: they must not leave.
    // "hold" takes the only slot; when it ends, pump() sends "go", answered at once, whose
    // done() cancels: "after" (still waiting) must never be sent.
    const got2 = [], sent2 = [];
    let holdOk = null;
    const q2 = createQueue({
        limit: 1,
        send: (msg, ok) => { sent2.push(msg.member); if (msg.member === "go") ok("go"); else holdOk = ok; },
        now: () => 0,
    });
    q2.call({ service: "s", path: "/", member: "hold" }, v => got2.push(v));
    q2.call({ service: "s", path: "/", member: "go" }, v => { got2.push(v); q2.cancel(); });
    q2.call({ service: "s", path: "/", member: "after" }, v => got2.push(v));
    holdOk("hold");
    check("cancel in sync done: waiting call not sent", sent2, ["hold", "go"]);
    check("cancel in sync done: dones", got2, ["hold", "go"]);
    check("cancel in sync done: not busy", q2.busy(), false);
}

// 5. call() from inside a done(): the limit holds, calls leave in arrival order.
{
    const bus = setup({ limit: 2 });
    bus.queue.call(bus.msg("s", "a"), () => bus.queue.call(bus.msg("s", "inner"), () => {}));
    bus.queue.call(bus.msg("s", "b"), () => {});
    bus.queue.call(bus.msg("s", "c"), () => {});
    bus.sent[0].ok(1);                         // a done -> inner queued after c
    check("reentrant: limit kept", bus.sent.length, 3);
    check("reentrant: order", bus.sent.map(s => s.msg.member), ["a", "b", "c"]);
    bus.sent[1].ok(1);
    check("reentrant: inner after c", bus.sent.map(s => s.msg.member), ["a", "b", "c", "inner"]);
}

// 6. A double answer (reply then error) calls done once.
{
    const bus = setup({ limit: 1 });
    const got = [];
    bus.queue.call(bus.msg(), v => got.push(v));
    bus.sent[0].ok("first");
    bus.sent[0].err("second");
    bus.sent[0].ok("third");
    check("double answer: one done", got, ["first"]);
    check("double answer: no warning", bus.warnings, []);
}

// 7. Several calls to one service sent at different times: each has its own timeout.
{
    const bus = setup({ limit: 3, timeout: 100 });
    const got = [];
    bus.queue.call(bus.msg("s", "a"), v => got.push("a:" + v));
    bus.clock = 50;
    bus.queue.call(bus.msg("s", "b"), v => got.push("b:" + v));
    bus.clock = 100;
    bus.queue.tick();
    check("own timeout: only the first ended", got, ["a:null"]);
    bus.sent[1].ok("late but in time");
    check("own timeout: second still answered", got, ["a:null", "b:late but in time"]);
}

// 8. Default options: limit 4, timeout 5000.
{
    const sent = [];
    let clock = 0;
    const got = [];
    const queue = createQueue({ send: (msg, ok, err) => sent.push(msg), now: () => clock });
    for (let i = 0; i < 6; i++) queue.call({ service: "s" + i, path: "/", member: "m" }, v => got.push(v));
    check("defaults: limit 4", sent.length, 4);
    clock = 4999; queue.tick();
    check("defaults: not before 5000 ms", got.length, 0);
    clock = 5000; queue.tick();
    check("defaults: given up at 5000 ms", got.length, 4);
}

// onTimeout(msg): once per call given up, before its done; not for the dropped ones.
{
    const order = [];
    const bus = setup({ limit: 1, timeout: 100, onTimeout: m => order.push("timeout:" + m.service) });
    bus.queue.call(bus.msg("org.kde.frozen"), v => order.push("done:" + v));
    bus.queue.call(bus.msg("org.kde.frozen"), v => order.push("dropped:" + v));
    bus.queue.call(bus.msg("org.kde.ok"), v => order.push("ok:" + v));
    bus.clock = 100;
    bus.queue.tick();
    bus.sent[1].ok("x");
    bus.sent[0].err("late");
    check("onTimeout: once, before done", order,
          ["timeout:org.kde.frozen", "done:null", "dropped:null", "ok:x"]);
}

console.log(failed ? `${failed} failure(s)` : "OK: all cases");
process.exit(failed ? 1 : 0);
