const $ = i => document.getElementById(i);
const send = (n, ...a) => window.legacy && window.legacy.triggerServerEvent ? (window.legacy.triggerServerEvent("lwo:" + n, ...a), true) : false;

const el = (t, c, x) => {
    const e = document.createElement(t);
    if (c) {
        e.className = c;
    }
    if (x !== undefined) {
        e.textContent = x;
    }
    return e;
};

let D = null, L = null, sel = -1, T, built = "";
const act = (what, a, b) => send("do", what, sel, ...[a, b].filter(v => v !== undefined));
const run = (what, a) => send("do", what, null, ...(a === undefined ? [] : [a]));

(function hello(n) {
    if (!L && n < 30) {
        send("adminhello");
        setTimeout(() => hello(n + 1), 600);
    }
})(0);

function toast(t) {
    const e = $("toast");
    e.textContent = t;
    e.style.opacity = 1;
    clearTimeout(T);
    T = setTimeout(() => e.style.opacity = 0, 3000);
}

document.querySelectorAll(".tab").forEach(b => b.onclick = () => {
    shut();
    document.querySelectorAll(".v").forEach(v => v.classList.toggle("hide", v.id !== b.dataset.v));
    document.querySelectorAll(".tab").forEach(x => x.classList.toggle("on", x === b));
});

$("x").onclick = () => send("admin");

addEventListener("keydown", e => {
    if (e.key === "F2" || e.key === "Escape") {
        e.preventDefault();
        if (e.repeat) {
            return;
        }
        if (menu && e.key === "Escape") {
            shut();
        }
        else {
            send("admin");
        }
    }
});

const btn = (t, f, c) => {
    const b = el("button", c, t);
    b.onclick = () => f(b);
    return b;
};

/* a button that has to be pressed twice */
const sure = (t, f) => btn(t, b => {
    if (b.dataset.s) {
        delete b.dataset.s;
        b.textContent = t;
        b.className = "bad";
        f();
    }
    else {
        b.dataset.s = 1;
        b.textContent = "Press again";
        b.className = "sure";
        setTimeout(() => {
            delete b.dataset.s;
            b.textContent = t;
            b.className = "bad";
        }, 2500);
    }
}, "bad");

const inp = (p, c) => {
    const i = el("input", c);
    i.placeholder = p;
    i.maxLength = 160;
    i.spellcheck = false;
    return i;
};

/* a drop-down drawn by the page: the game's browser has no window for a real <select> to open its list in */
let menu = null;

function shut() {
    if (menu) {
        menu.remove();
        menu.owner.classList.remove("open");
        menu = null;
    }
}

function pick(l, first) {
    const b = el("button", "pick"), t = el("span");
    let v = first ? "" : l.length ? l[0][0] : "";
    b.append(t);
    const text = () => t.textContent = (l.find(x => String(x[0]) === String(v)) || [0, first || ""])[1];
    Object.defineProperty(b, "value", { get: () => v, set: x => {
            v = x;
            text();
        } });
    text();
    b.onclick = () => {
        const was = menu && menu.owner === b;
        shut();
        if (was) {
            return;
        }
        const m = menu = el("div");
        const o = el("div", "l");
        const q = b.getBoundingClientRect();
        const h = innerHeight;
        const down = h - q.bottom;
        const up = q.top;
        const below = down > h * .36 || down >= up;
        m.id = "menu";
        m.owner = b;
        b.classList.add("open");
        const fill = f => {
            o.innerHTML = "";
            l.filter(x => x[1].toLowerCase().includes(f)).forEach(x => {
                const d = el("div", String(x[0]) === String(v) ? "on" : "", x[1]);
                d.onclick = () => {
                    b.value = x[0];
                    shut();
                };
                o.append(d);
            });
        };
        fill("");
        if (l.length > 12) {
            const f = inp("Search");
            f.oninput = () => fill(f.value.toLowerCase());
            m.append(f);
            setTimeout(() => f.focus(), 0);
        }
        m.append(o);
        m.style.minWidth = q.width + "px";
        m.style.maxHeight = Math.min(h * .5, (below ? down : up) - h * .02) + "px";
        m.style[below ? "top" : "bottom"] = (below ? q.bottom : h - q.top) + "px";
        document.body.append(m);
        m.style.left = Math.max(0, Math.min(q.left, innerWidth - m.offsetWidth - 8)) + "px";
    };
    return b;
}

addEventListener("pointerdown", e => {
    if (menu && !menu.contains(e.target) && !menu.owner.contains(e.target)) {
        shut();
    }
}, true);

addEventListener("scroll", e => {
    if (menu && !menu.contains(e.target)) {
        shut();
    }
}, true);

const row = (name, ...e) => {
    const g = el("div", "g"), r = el("div", "r");
    g.append(el("h3", "", name), r);
    r.append(...e);
    return g;
}, tog = (k, t, f) => {
    const b = btn(t, f);
    b.dataset.k = k;
    return b;
};

const amount = (i, f) => {
    const n = parseInt(i.value, 10);
    if (n) {
        f(n);
    }
    else {
        toast("Type an amount.");
    }
};

function lists(l) {
    L = l;
    world();
    if (D) {
        data(D);
    }
}

function data(d) {
    D = d;
    $("rank").textContent = d.role === "head" ? "Head admin" : "Admin";
    document.querySelectorAll(".head").forEach(e => e.classList.toggle("hide", d.role !== "head"));
    if (!d.players.some(p => p.id === sel)) {
        sel = d.me;
    }
    const li = $("list");
    li.innerHTML = "";
    d.players.forEach(p => {
        const e = el("div", "p" + (p.id === sel ? " on" : ""));
        const n = el("b", "", p.name);
        const r = el("em", "", p.role === "head" ? "Head admin" : p.role ? "Admin" : "");
        const h = el("div", "hp");
        const i = el("i");
        i.style.width = (p.in ? Math.min(100, p.hp) : 0) + "%";
        h.append(i);
        e.append(n, r, el("span", "", [p.where, p.muted && "muted", p.frozen && "frozen", p.god && "god", p.fly && "flying", p.ghost && "hidden"].filter(Boolean).join(", ")), el("span", "", p.ping + " ms"), h);
        e.onclick = () => {
            sel = p.id;
            data(D);
        };
        li.append(e);
    });
    mine();
    const p = d.players.find(p => p.id === sel);
    if (p && L) {
        const key = [p.id, d.role, p.role, p.account].join();
        if (key !== built) {
            built = key;
            detail(p);
        }
        live(p);
    }
    if (L) {
        $("s1").textContent = d.run.state;
        $("s2").textContent = d.run.alive + (d.run.coming ? " +" + d.run.coming : "");
        $("s3").textContent = d.players.filter(p => p.in).length;
        $("world").querySelectorAll("[data-k]").forEach(b => b.classList.toggle("on", b.dataset.k === "pause" ? d.run.paused : b.dataset.k === d.run.level || b.dataset.k === d.run.light));
    }
    const t = $("lt");
    t.innerHTML = "";
    if (!d.log.length) {
        t.append(el("caption", "none", "Nothing yet."));
    }
    d.log.forEach(l => {
        const r = t.insertRow();
        r.insertCell().textContent = new Date(l[0] * 1000).toLocaleString([], { month: "short", day: "numeric", hour: "2-digit", minute: "2-digit" });
        r.insertCell().textContent = l[1];
        r.insertCell().textContent = l[2];
    });
}

/* own powers, always at hand */
function mine() {
    const m = $("me"), p = D.players.find(p => p.id === D.me);
    if (!m.children.length) {
        [["fly", "Fly"], ["god", "God mode"], ["ghost", "Hide from zombies"]].forEach(([k, t]) => {
            const b = btn(t, () => send("do", k, D.me));
            b.dataset.k = k;
            m.append(b);
        });
    }
    [...m.children].forEach(b => b.classList.toggle("on", !!p[b.dataset.k]));
}

function detail(p) {
    const w = $("who"), self = p.id === D.me;
    shut();
    w.innerHTML = "";
    const c = el("div");
    c.id = "card";
    c.append(el("b", "", p.name));
    ["coins", "kills", "warns"].forEach(k => {
        const d = el("div", "", k[0].toUpperCase() + k.slice(1)), s = el("strong");
        s.dataset.f = k;
        d.prepend(s);
        c.append(d);
    });
    w.append(c);
    const coins = inp("Amount", "n");
    coins.type = "number";
    const shop = pick([["all", "Everything"], ...L.shop], "Shop item");
    if (p.account) {
        w.append(row("Coins", btn("+100", () => act("coins", 100)), btn("+1,000", () => act("coins", 1000)), btn("+10,000", () => act("coins", 10000)), coins, btn("Give", () => amount(coins, n => act("coins", Math.abs(n)))), btn("Take", () => amount(coins, n => act("coins", -Math.abs(n))))), row("Shop", shop, btn("Give for free", () => shop.value ? act("unlock", shop.value) : toast("Choose a shop item."))));
    }
    const gun = pick(L.guns);
    const q = pick([[3, "Military"], [2, "Clean"], [1, "Worn"]]);
    const it = pick(L.items);
    const place = pick(L.places.map(x => [x, x[0].toUpperCase() + x.slice(1)]));
    const look = pick(L.skins);
    w.append(row("Gear", gun, q, btn("Give gun", () => act("gun", gun.value, +q.value)), it, btn("Give item", () => act("item", it.value)), btn("Refill ammo", () => act("refill"))), row("Health", btn("Heal", () => act("heal")), btn("Revive", () => act("revive")), tog("god", "God mode", () => act("god")), tog("ghost", "Hide from zombies", () => act("ghost")), btn("Knock down", () => act("down"), "bad"), sure("Kill", () => act("kill"))), row("Move", tog("fly", "Fly", () => act("fly")), ...(self ? [] : [btn("Go to", () => act("go")), btn("Bring here", () => act("bring")), btn("Watch", () => {
            act("spy");
            send("admin");
        })]), tog("frozen", "Freeze", () => act("freeze")), place, btn("Send there", () => act("place", place.value)), btn("To lobby", () => act("lobby"))), row("Fun", btn("Slap", () => act("slap")), btn("Launch", () => act("launch")), btn("Explode", () => act("explode")), btn("Set on fire", () => act("burn")), btn("Scare", () => act("scare")), btn("Drunk", () => act("drunk")), btn("Dance", () => act("dance")), look, btn("Change look", () => act("look", +look.value)), btn("Own look", () => act("look", 0))));
    if (self) {
        w.append(row("Watching", btn("Stop watching", () => act("spy"))));
        return;
    }
    const say = inp("Message or warning");
    const why = inp("Reason");
    const how = pick([[1, "1 hour"], [24, "1 day"], [72, "3 days"], [168, "1 week"], [720, "30 days"], [0, "Forever"]]);
    how.value = 24;
    const text = f => say.value.trim() ? (f(say.value), say.value = "") : toast("Type a message first.");
    w.append(row("Talk", say, btn("Message", () => text(t => act("message", t))), btn("Warn", () => text(t => act("warn", t))), tog("muted", "Mute radio", () => act("mute"))), row("Remove", why, sure("Kick", () => act("kick", why.value)), how, sure("Ban", () => act("ban", why.value, +how.value))));
    if (D.role === "head" && p.account) {
        w.append(row("Rights", sure(p.role ? "Remove admin" : "Make admin", () => act("promote"))));
    }
}

function live(p) {
    $("who").querySelectorAll("[data-f]").forEach(e => e.textContent = p[e.dataset.f].toLocaleString());
    $("who").querySelectorAll("[data-k]").forEach(b => b.classList.toggle("on", !!p[b.dataset.k]));
}

function world() {
    const w = $("world");
    w.innerHTML = "";
    const s = el("div", "stat");
    [["s1", "Stage"], ["s2", "Zombies"], ["s3", "Playing"]].forEach(([i, t]) => {
        const d = el("div"), b = el("b");
        b.id = i;
        d.append(b, t);
        s.append(d);
    });
    const n = inp("How many", "n"), a = inp("Message to everyone");
    n.type = "number";
    n.value = 20;
    const keyed = (k, t, f) => {
        const b = btn(t, f);
        b.dataset.k = k;
        return b;
    };
    w.append(s, row("Zombies", n, btn("Call horde", () => amount(n, v => run("horde", v))), ...["brute", "stalker", "screamer", "bloater"].map(k => btn(k[0].toUpperCase() + k.slice(1), () => run("special", k))), btn("Remove all", () => run("clear")), keyed("pause", "Stop new ones", () => run("pause"))), row("Difficulty", ...[["normal", "Normal"], ["hard", "Hard"], ["nightmare", "Nightmare"]].map(([k, t]) => keyed(k, t, () => run("level", k)))), row("Team", btn("Heal and revive all", () => run("healall")), btn("Refill all", () => run("refillall")), btn("Bring all here", () => run("bringall")), btn("Drop supplies here", () => run("supplies"))), row("Progress", btn("Set checkpoint", () => run("checkpoint")), btn("End the hold-out", () => run("gate")), sure("Restart from checkpoint", () => run("restart")), sure("Finish as won", () => run("win")), sure("End the run", () => run("stop"))), row("Light", ...[["night", "Night"], ["dusk", "Dusk"], ["day", "Day"]].map(([k, t]) => keyed(k, t, () => run("light", k)))), row("Announce", a, btn("Send", () => a.value.trim() ? (run("announce", a.value), a.value = "") : toast("Type a message first."))));
}

const day = t => new Date(t * 1000).toLocaleString([], { year: "numeric", month: "short", day: "numeric", hour: "2-digit", minute: "2-digit" });

function table(t, heads, l, empty, fn) {
    t.innerHTML = "";
    if (!l.length) {
        return void t.append(el("caption", "none", empty));
    }
    const h = t.insertRow();
    heads.forEach(x => h.append(el("th", "", x)));
    l.forEach(x => {
        const r = t.insertRow();
        fn(x).forEach(c => {
            const d = r.insertCell();
            c instanceof Node ? d.append(c) : d.textContent = c;
        });
    });
}

function bans(l) {
    table($("bt"), ["Name", "Reason", "By", "Since", "Ends", ""], l, "Nobody is banned.", b => [b[1], b[2], b[3], day(b[4]), b[5] ? day(b[5]) : "Never", sure("Unban", () => run("unban", b[0]))]);
}

function admins(l) {
    table($("at"), ["Name", "Made admin by", "Since", ""], l, "No other admins. Choose a player and press Make admin.", a => [a[1], a[2], day(a[3]), sure("Remove", () => run("demote", a[0]))]);
}
