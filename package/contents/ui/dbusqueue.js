// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// A queue for D-Bus calls: at most `limit` calls on the bus at a time, each one given up
// after `timeout` ms.
//
// Why: reading an application sent one call per action all at once (Dolphin: 131 GetAll),
// and asyncCall gives no say over how long to wait: Qt's default, 25 s. An application that
// hangs (frozen, stopped in a debugger) kept `loading` true for those 25 s (measured on a
// stopped KWrite, 2026-12-17: 25.2 s; 5.0 s with this queue). Now a call without an answer
// ends with done(null) after `timeout`, and the calls still waiting for the same service end
// with done(null) at once instead of each waiting too (those already sent wait for their own
// timeout: sent together, they end at the same tick).
// Idea from the fork Me-Maped/whats-the-shortcut (its QueryQueue.qml), written again here.
//
// QML's JavaScript has no setTimeout: time comes from outside. The owner calls tick() from
// a Timer while busy (onActive tells it when to start). Plain JS (no .pragma library) so
// that node can load it: tests/test_dbusqueue.js.
//
// createQueue({ send, limit, timeout, now, warn, onActive, onTimeout }):
//   send(msg, onReply(value), onError(message))   sends msg ({service, path, iface, member…})
//   call(msg, done, wanted)  done(value), or done(null) on error / timeout / dead service.
//                            wanted() (optional) is asked when the call is about to be sent:
//                            false = drop it, done is never called.
//   cancel()                 forgets every waiting and running call (their done is never
//                            called, late answers are ignored) and the dead services.
//   tick()                   gives up the calls older than `timeout`; returns busy().
//   busy()                   true while calls are waiting or running.
//   onTimeout(msg) (option)  called for each call given up after `timeout`, before its done.

function createQueue(options) {
    const send = options.send;
    const limit = options.limit || 4;
    const timeout = options.timeout || 5000;
    const now = options.now || (() => Date.now());
    const warn = options.warn || (() => {});
    const onActive = options.onActive || (() => {});
    const onTimeout = options.onTimeout || (() => {});

    let waiting = [];   // {msg, done, wanted}
    let running = [];   // same + started, settled
    let dead = {};      // service -> true: one of its calls timed out, give up the others

    const describe = msg => msg.service + " " + msg.path + " " + msg.member;

    function finish(call, value) {
        if (call.settled) return;
        call.settled = true;
        running.splice(running.indexOf(call), 1);
        try {
            call.done(value);
        } finally {
            pump();
        }
    }

    function pump() {
        while (running.length < limit && waiting.length > 0) {
            const call = waiting.shift();
            if (call.wanted && !call.wanted()) continue;
            if (dead[call.msg.service]) {
                // Caught here: an exception would leave the other calls waiting for good
                // (tick() does not send anything).
                try { call.done(null); } catch (e) { warn(describe(call.msg) + ": " + e); }
                continue;
            }
            call.started = now();
            call.settled = false;
            running.push(call);
            try {
                send(call.msg,
                     value => finish(call, value),
                     message => {
                         // Not for a call already given up (timeout, cancel()): Qt still
                         // reports its own 25 s timeout later.
                         if (!call.settled) warn(describe(call.msg) + ": " + message);
                         finish(call, null);
                     });
            } catch (e) {
                // e.g. an API missing from an older Plasma: this call fails, not the queue.
                warn(describe(call.msg) + ": " + e);
                finish(call, null);
            }
        }
    }

    function call(msg, done, wanted) {
        waiting.push({ msg: msg, done: done, wanted: wanted });
        onActive();
        pump();
    }

    function cancel() {
        for (const c of running) c.settled = true;
        waiting = [];
        running = [];
        dead = {};
    }

    function tick() {
        const t = now();
        for (const c of running.slice()) {
            if (c.settled || t - c.started < timeout) continue;
            dead[c.msg.service] = true;
            warn(describe(c.msg) + ": no answer after " + timeout + " ms");
            onTimeout(c.msg);
            finish(c, null);
        }
        return busy();
    }

    function busy() {
        return running.length > 0 || waiting.length > 0;
    }

    return { call: call, cancel: cancel, tick: tick, busy: busy };
}

if (typeof module !== "undefined")
    module.exports = { createQueue: createQueue };
