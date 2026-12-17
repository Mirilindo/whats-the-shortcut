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

console.log(failed ? `${failed} failure(s)` : "OK: all cases");
process.exit(failed ? 1 : 0);
