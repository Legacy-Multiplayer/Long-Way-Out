const $ = i => document.getElementById(i);
const send = (n, ...a) => window.legacy && window.legacy.triggerServerEvent ? (window.legacy.triggerServerEvent("lwo:" + n, ...a), true) : false;
let mode = "", S = { room: null, rooms: [] }, MAPS = [], T, tries = 0;
let music, shopMode = "chars", kind = "", sel = { chars: "", guns: "", wear: "" };
let IMGS = ["street", "depot", "alley"], bi = 0, BT;

function next() {
    clearTimeout(BT);
    [...$("bg").children].forEach((e, i) => e.style.opacity = i === bi ? 1 : 0);
    bi = (bi + 1) % IMGS.length;
    BT = setTimeout(next, 9000);
}

function scenery(l) {
    if ($("bg").children.length && l.join() === IMGS.join()) {
        return;
    }
    IMGS = l;
    bi = 0;
    $("bg").innerHTML = "";
    l.forEach(n => {
        const i = document.createElement("i");
        i.style.backgroundImage = "url(img/" + n + ".jpg)";
        $("bg").append(i);
    });
    requestAnimationFrame(next);
}

scenery(IMGS);
music = new Audio("snd/ambience.ogg");
music.loop = true;
music.volume = .45;
music.play().catch(() => { });

function admin(on) {
    $("adm").classList.toggle("hide", !on);
}

$("adm").onclick = () => send("admin");

addEventListener("keydown", e => {
    if (e.key === "F2") {
        e.preventDefault();
        if (!e.repeat && mode) {
            send("admin");
        }
    }
});

function pause(on) {
    on ? music.pause() : music.play().catch(() => { });
}

/* a phone has buttons in the game, so the guide names those */
if (PHONE) {
    $("free").textContent = "Break free";
    const t = document.querySelector("#help table");
    t.innerHTML = "";
    [
        ["Wide button", "Says what it does: search, use, open. Hold it to help a teammate up"], ["Medkit, pills", "Heal yourself"], ["Bomb", "Lures the dead, then goes off"], ["Light", "Flashlight"], ["Backpack", "Use or drop what you carry, and the way back to your lobby"], ["Your gun", "Tap its picture to change guns"], ["Microphone", "Talk to your team on the radio"]
    ].forEach(l => {
        const r = t.insertRow();
        l.forEach(x => r.insertCell().textContent = x);
    });
}

$("vr").oninput = () => {
    music.volume = $("vr").value / 100 * .55;
};

$("vr").onchange = () => send("volume", +$("vr").value);

document.querySelectorAll(".tab[data-v]").forEach(b => b.onclick = () => {
    document.querySelectorAll(".view").forEach(v => v.classList.toggle("hide", v.id !== b.dataset.v));
    document.querySelectorAll(".tab").forEach(x => x.classList.toggle("on", x === b));
    if (b.dataset.m) {
        shopMode = b.dataset.m;
        draw();
    }
});

function toast(t) {
    const e = $("toast");
    e.textContent = t;
    e.style.opacity = 1;
    clearTimeout(T);
    T = setTimeout(() => e.style.opacity = 0, 2800);
}

(function hello() {
    if (mode || tries++ > 20) {
        return;
    }
    send("hello");
    setTimeout(hello, 1500);
})();

function setup(name, exists, problem) {
    if (mode) {
        return;
    }
    const w = $("who1");
    w.textContent = "";
    const b = document.createElement("b");
    b.textContent = name;
    if (problem) {
        w.append(b);
        $("msg").textContent = problem;
        return;
    }
    mode = exists ? "login" : "register";
    w.append(exists ? "Welcome back, " : "New survivor: ", b);
    $("p2").classList.toggle("hide", exists);
    $("go").textContent = exists ? "Log in" : "Create account";
    $("f").classList.remove("hide");
    if (!PHONE) {
        $("p1").focus();
    }
}

$("f").onsubmit = e => {
    e.preventDefault();
    const p = $("p1").value;
    if (p.length < 6) {
        return $("msg").textContent = "Passwords have at least 6 characters.";
    }
    if (mode === "register" && p !== $("p2").value) {
        return $("msg").textContent = "The passwords don't match.";
    }
    $("go").disabled = true;
    $("msg").textContent = "";
    if (!send(mode, p)) {
        failed("The game is not connected.");
    }
};

function failed(t) {
    $("go").disabled = false;
    $("p1").value = $("p2").value = "";
    $("msg").textContent = t;
}

$("guest").onclick = () => send("guest");

function entered(n, maps) {
    mode = mode || "guest";
    MAPS = maps;
    $("newname").placeholder = n + "'s lobby";
    $("login").classList.add("hide");
    $("lobby").classList.remove("hide");
}

/* lobbies: a list to choose from, or the one you are in */
const make = (t, c, x) => {
    const e = document.createElement(t);
    if (c) {
        e.className = c;
    }
    if (x !== undefined) {
        e.textContent = x;
    }
    return e;
};

const room = (...a) => send("room", ...a);
const mapOf = k => MAPS.find(m => m.key === k) || { name: "", about: "", img: [], pay: 1 };

const LEVELS = {
    normal: ["Normal", "For a first run. Specials now and then.", 1], hard: ["Hard", "Bigger hordes, harder hits, more specials.", 1.5], nightmare: ["Nightmare", "Up to 80 at once and a special every few seconds.", 2.5]
};

$("quick").onclick = () => room("quick");
$("newpriv").onclick = () => $("newpriv").classList.toggle("on");

$("make").onsubmit = e => {
    e.preventDefault();
    room("create", $("newname").value, $("newpriv").classList.contains("on"));
    $("newname").value = "";
};

$("bycode").onsubmit = e => {
    e.preventDefault();
    const c = $("codein").value.trim();
    if (c.length < 4) {
        return toast("A code has 4 letters.");
    }
    room("join", c);
    $("codein").value = "";
};

$("quit").onclick = () => room("quit");
$("rname").onchange = () => room("name", $("rname").value);

$("rname").onkeydown = e => {
    if (e.key === "Enter") {
        $("rname").blur();
    }
};

$("code").querySelector("button").onclick = () => room("code");
document.querySelectorAll("#set .sw").forEach(b => b.onclick = () => room(b.dataset.k, !b.classList.contains("on")));

for (let n = 1; n < 5; n++) {
    const b = make("button", "", n);
    b.onclick = () => room("size", n);
    $("seats").append(b);
}

for (const n in LEVELS) {
    const b = make("button", "", LEVELS[n][0]);
    b.dataset.n = n;
    b.onclick = () => room("level", n);
    $("sizes").append(b);
}

function browse() {
    const l = S.rooms, o = $("rooms"), y = o.scrollTop;
    $("count1").textContent = (l.length === 1 ? "1 open lobby" : l.length + " open lobbies") + ", " + S.online + (S.online === 1 ? " survivor" : " survivors") + " online";
    o.innerHTML = "";
    if (!l.length) {
        o.append(make("div", "empty", "Nobody has an open lobby right now. Make one and it shows up here for everyone."));
    }
    l.forEach(r => {
        const m = mapOf(r.map);
        const d = make("div", "rm");
        const p = make("div", "pic");
        const t = make("div");
        const b = make("button", "", "Join");
        const full = r.n >= r.size;
        const shut = r.running && !r.late;
        t.style.minWidth = 0;
        p.style.backgroundImage = "url(img/" + m.img[0] + ".jpg)";
        t.append(make("b", "", r.name), make("span", "", m.name + ", " + LEVELS[r.level][0] + ". " + (r.running ? "Playing: " + r.goal : "Waiting to start")));
        b.disabled = full || shut;
        if (full) {
            b.textContent = "Full";
        }
        else if (shut) {
            b.textContent = "Playing";
        }
        b.onclick = () => room("join", r.id);
        d.append(p, t, make("em", "", r.n + "/" + r.size), b);
        o.append(d);
    });
    o.scrollTop = y;
}

function inside() {
    const r = S.room;
    const me = r.members.find(p => p.id === S.me) || {};
    const host = me.host;
    const m = mapOf(r.map);
    const free = host && !r.running;
    if (document.activeElement !== $("rname")) {
        $("rname").value = r.name;
    }
    $("rname").disabled = !host;
    const g = $("maps");
    g.innerHTML = "";
    MAPS.forEach(x => {
        const b = make("button", "map" + (x.key === r.map ? " on" : ""));
        b.style.backgroundImage = "url(img/" + x.img[0] + ".jpg)";
        b.append(make("b", "", x.name));
        b.disabled = !free;
        b.onclick = () => room("map", x.key);
        g.append(b);
    });
    $("about").textContent = m.about;
    [...$("sizes").children].forEach(b => {
        b.classList.toggle("on", b.dataset.n === r.level);
        b.disabled = !free;
    });
    const pay = LEVELS[r.level][2] * m.pay;
    $("note").textContent = LEVELS[r.level][1] + " Getting out pays " + Math.round(100 * pay) + " coins.";
    $("n").textContent = r.members.length + " of " + r.size + " survivors";
    const w = $("who");
    w.innerHTML = "";
    for (let i = 0; i < r.size; i++) {
        const p = r.members[i];
        if (!p) {
            w.append(make("div", "none", "Open place"));
            continue;
        }
        const d = make("div", "p" + (p.ready || p.host || p.out ? " set" : ""));
        const f = make("img");
        const t = make("div");
        const a = make("div", "do");
        t.style.minWidth = 0;
        f.src = "icons/" + p.skin + ".png";
        f.alt = "";
        t.append(make("b", "", p.name + (p.id === S.me ? " (you)" : "")), make("span", "", (p.host ? "Host" : "") + (p.out ? (p.host ? ", in " : "In ") + m.name : p.host ? "" : p.ready ? "Ready" : "Not ready")));
        if (host && p.id !== S.me) {
            const h = make("button", "", "Make host"), k = make("button", "", "Kick");
            h.onclick = () => room("host", p.id);
            k.onclick = () => {
                if (k.className) {
                    return room("kick", p.id);
                }
                k.className = "sure";
                k.textContent = "Sure?";
                setTimeout(() => {
                    k.className = "";
                    k.textContent = "Kick";
                }, 2500);
            };
            a.append(h, k);
        }
        d.append(f, t, a);
        w.append(d);
    }
    $("code").querySelector("b").textContent = r.code;
    $("code").querySelector("button").classList.toggle("hide", !host);
    document.querySelectorAll("#set .sw").forEach(b => {
        b.classList.toggle("on", r[b.dataset.k]);
        b.disabled = !host;
    });
    document.querySelectorAll("#seats button").forEach((b, i) => {
        b.classList.toggle("on", i + 1 === r.size);
        b.disabled = !host || i + 1 < r.members.length;
    });
    $("going").textContent = r.running ? "Playing now: " + r.goal + "." : "";
    const p = $("play"), late = r.members.filter(x => !x.host && !x.ready).length;
    p.className = "go";
    if (r.running) {
        p.textContent = "Join the game";
        p.onclick = () => room("play");
    }
    else if (host) {
        p.textContent = late ? "Waiting for " + late + " to get ready" : "Start";
        p.className = late ? "wait" : "go";
        p.onclick = () => room("start");
    }
    else {
        p.textContent = me.ready ? "Ready. Waiting for the host" : "Ready up";
        p.className = me.ready ? "yes" : "go";
        p.onclick = () => room("ready");
    }
    scenery(m.img);
}

function state(s) {
    S = s;
    $("coins").textContent = s.guest ? "Guest, no coins" : s.coins + " coins";
    $("find").classList.toggle("hide", !!s.room);
    $("room").classList.toggle("hide", !s.room);
    if (s.room) {
        inside();
    }
    else {
        browse();
        scenery(["street", "harrow1", "depot"]);
    }
}

let D = { wear: [], chars: [], guns: [], types: [] };

function shop(d) {
    D = d;
    draw();
    bag();
    closet();
    bought();
}

const thing = i => i.type === "object" || i.type === "fx";
const pic = i => "icons/" + (i.type && !thing(i) ? "w_" + i.key.replace(/^std_/, "") : i.key) + ".png";
const typeName = k => (D.types.find(t => t.key === k) || {}).name || "";

function tile(i, note, on, fn) {
    const s = document.createElement("div");
    const m = document.createElement("img");
    const d = document.createElement("div");
    const n = document.createElement("b");
    const p = document.createElement("span");
    s.className = "s" + (on ? " sel" : "") + (i.equipped ? " eq" : "");
    m.src = pic(i);
    m.alt = "";
    n.textContent = i.name;
    p.textContent = note;
    d.append(n, p);
    s.append(m, d);
    s.onclick = fn;
    return s;
}

/* the shop: characters and weapons each have their own tab */
function draw() {
    const guns = shopMode === "guns", all = D[shopMode].filter(i => !guns || i.price > 0);
    $("shopv").classList.toggle("guns", guns);
    const k = $("kinds");
    const wear = shopMode === "wear";
    const kinds = wear ? [{ key: "object", name: "Objects" }, { key: "fx", name: "Effects" }] : D.types;
    k.innerHTML = "";
    if (kind && !kinds.some(t => t.key === kind)) {
        kind = "";
    }
    if (guns || wear) {
        [{ key: "", name: "All" }, ...kinds.filter(t => all.some(i => i.type === t.key))].forEach(t => {
            const b = document.createElement("button");
            b.textContent = t.name;
            b.className = t.key === kind ? "on" : "";
            b.onclick = () => {
                kind = t.key;
                draw();
            };
            k.append(b);
        });
    }
    const list = all.filter(i => shopMode === "chars" || !kind || i.type === kind);
    if (!list.length) {
        return;
    }
    let c = list.find(i => i.key === sel[shopMode]) || list.find(i => i.equipped) || list[0];
    sel[shopMode] = c.key;
    const g = $("grid"), y = g.scrollTop;
    g.innerHTML = "";
    list.forEach(i => g.append(tile(i, i.equipped ? "In use" : i.owned ? "Owned" : i.price, i === c, () => {
        sel[shopMode] = i.key;
        draw();
    })));
    g.scrollTop = y;
    $("bi").src = pic(c);
    $("bn").textContent = c.name;
    $("bt").textContent = guns ? "Skin for the " + typeName(c.type) : wear ? c.type === "fx" ? "Effect to wear" : "Object to wear" : "Character";
    const b = $("bb");
    b.className = c.owned ? "" : "go";
    b.disabled = c.equipped || !c.owned && (S.guest || S.coins < c.price);
    b.textContent = c.equipped ? "In use" : c.owned ? wear ? "Put on" : "Use" : S.guest ? "Log in to buy" : S.coins < c.price ? c.price + " coins, you have " + S.coins : "Buy for " + c.price + " coins";
    b.onclick = () => send(!c.owned ? "buy" : wear ? "fit" : "equip", c.key);
}

/* the inventory: one character, and one skin for each type of gun */
function bag() {
    const me = D.chars.find(i => i.equipped) || D.chars[0], o = $("own"), y = o.scrollTop;
    if (!me) {
        return;
    }
    $("wi").src = pic(me);
    $("wn").textContent = me.name;
    o.innerHTML = "";
    const head = t => {
        const h = document.createElement("h3");
        h.textContent = t;
        o.append(h);
    };
    const use = i => tile(i, i.equipped ? "In use" : "", i.equipped, () => i.equipped || S.guest || send("equip", i.key));
    head("Characters you own");
    const l = document.createElement("div");
    l.className = "line";
    D.chars.filter(i => i.owned).forEach(i => l.append(use(i)));
    o.append(l);
    head("Weapons, one skin per type");
    D.types.forEach(t => {
        const w = document.createElement("div");
        const b = document.createElement("b");
        const d = document.createElement("div");
        w.className = "gun";
        b.textContent = t.name;
        D.guns.filter(i => i.type === t.key && i.owned).forEach(i => {
            const e = use(i);
            if (i.key.startsWith("std_")) {
                e.querySelector("b").textContent = "Standard";
            }
            d.append(e);
        });
        w.append(b, d);
        o.append(w);
    });
    o.scrollTop = y;
}

$("custom").onclick = () => S.guest ? toast("Log in to customize your character.") : send("fit", "");

/* the fitting room. Places are kept here the way you see them on a survivor at rest (x right, y forward, z up); the
   server wants them in the bone's own axes, which the bone's idle pose gives */
let F = null;

let W = [];
let cur = "";
let tool = "look";
let cam = { yaw: 20, pitch: 6, dist: 2.6, z: 0 };
let goal = 0;
let want = "";
let sent = {};
let late = {};
let chosen = "";
let buying = "";
let cat = "";
let anim = 0;
let beat = 0;
const R = Math.PI / 180;
const mul = (a, b) => a.map(r => b[0].map((_, j) => r.reduce((s, v, k) => s + v * b[k][j], 0)));
const flip = m => m[0].map((_, j) => m.map(r => r[j]));
const app = (m, v) => m.map(r => r[0] * v[0] + r[1] * v[1] + r[2] * v[2]);

const euler = ([x, y, z]) => {
    const c = Math.cos, s = Math.sin;
    x *= R;
    y *= R;
    z *= R;
    return mul(mul([[c(z), -s(z), 0], [s(z), c(z), 0], [0, 0, 1]], [[1, 0, 0], [0, c(x), -s(x)], [0, s(x), c(x)]]), [[c(y), 0, s(y)], [0, 1, 0], [-s(y), 0, c(y)]]);
};

const angles = m => {
    const x = Math.asin(Math.max(-1, Math.min(1, m[2][1])));
    return (Math.abs(m[2][1]) < .9999 ? [x, Math.atan2(-m[2][0], m[2][2]), Math.atan2(-m[0][1], m[1][1])] : [x, 0, Math.atan2(m[1][0], m[0][0])]).map(a => a / R);
};

const about = (v, a) => {
    const c = Math.cos(a), s = Math.sin(a), t = 1 - c, [x, y, z] = v;
    return [
        [t * x * x + c, t * x * y - s * z, t * x * z + s * y], [t * x * y + s * z, t * y * y + c, t * y * z - s * x], [t * x * z - s * y, t * y * z + s * x, t * z * z + c]
    ];
};

const boneOf = i => F.bones.find(b => b.id === i);
const axes = b => [b.axes.slice(0, 3), b.axes.slice(3, 6), b.axes.slice(6, 9)];
const mine = () => W.find(w => w.key === cur);
const item = k => D.wear.find(i => i.key === k) || D.guns.find(i => i.key === k);

/* at most one message every ms for each kind, always ending with the newest */
function often(name, ms, go) {
    const run = () => {
        sent[name] = Date.now();
        late[name] = 0;
        go();
    };
    clearTimeout(late[name]);
    const w = ms - (Date.now() - (sent[name] || 0));
    if (w <= 0) {
        run();
    }
    else {
        late[name] = setTimeout(run, w);
    }
}

function look() {
    often("look", 30, () => send("look", cam.yaw, cam.pitch, cam.dist, cam.z));
    $("zoom").value = cam.dist;
}

function halt() {
    cancelAnimationFrame(goal);
}

function glide(to) {
    halt();
    const from = { ...cam }, t0 = performance.now();
    to.yaw = from.yaw + ((to.yaw - from.yaw) % 360 + 540) % 360 - 180;
    const step = now => {
        const t = Math.max(0, Math.min(1, (now - t0) / 600)), e = t * t * (3 - 2 * t);
        for (const k in to) {
            cam[k] = from[k] + (to[k] - from[k]) * e;
        }
        look();
        if (t < 1) {
            goal = requestAnimationFrame(step);
        }
    };
    goal = requestAnimationFrame(step);
}

function face(w) {
    const b = boneOf(w.bone);
    const z = b.at[2] + w.at[2] * .5;
    const y = b.at[1] + w.at[1];
    const x = b.at[0] + w.at[0];
    glide({
        yaw: y < -.12 ? 205 : x > .15 ? -40 : x < -.15 ? 40 : 20, pitch: 6, dist: b.part === "legs" ? 1.9 : 1.7, z: Math.max(-.75, Math.min(.7, z * .85))
    });
}

/* What is shown follows what is asked for a little behind, so a jump of the mouse or a slider becomes a movement. */
const place = (w, at, m, size) => {
    const a = axes(boneOf(w.bone));
    send("place", w.key, w.bone, ...app(a, at), ...angles(mul(a, m)), size);
};

function put(snap) {
    const w = mine();
    if (!w) {
        return;
    }
    w.at = w.at.map(v => Math.max(-.8, Math.min(.8, v)));
    if (snap) {
        w.now = null;
    }
    w.busy = true;
    if (!anim) {
        beat = performance.now();
        anim = requestAnimationFrame(ease);
    }
}

function ease(now) {
    anim = 0;
    const k = 1 - Math.exp(-Math.min(.1, Math.max(.001, (now - beat) / 1000)) * 28);
    beat = now;
    let more = false;
    W.forEach(w => {
        if (!w.busy) {
            return;
        }
        const goalM = euler(w.deg);
        const n = w.now || (w.now = { at: [...w.at], m: goalM, size: w.size });
        const d = w.at.map((v, i) => v - n.at[i]);
        const q = mul(goalM, flip(n.m));
        const turn = Math.acos(Math.max(-1, Math.min(1, (q[0][0] + q[1][1] + q[2][2] - 1) / 2)));
        if (Math.hypot(...d) < .0006 && turn < .004 && Math.abs(w.size - n.size) < w.base * .003 || turn > 3.1) {
            n.at = [...w.at];
            n.m = goalM;
            n.size = w.size;
            w.busy = false;
        }
        else {
            n.at = n.at.map((v, i) => v + d[i] * k);
            n.size += (w.size - n.size) * k;
            if (turn >= .004) {
                const s = 2 * Math.sin(turn);
                n.m = mul(about([(q[2][1] - q[1][2]) / s, (q[0][2] - q[2][0]) / s, (q[1][0] - q[0][1]) / s], turn * k), n.m);
            }
            more = true;
        }
        often("p" + w.key, 25, () => place(w, n.at, n.m, n.size));
    });
    if (more) {
        anim = requestAnimationFrame(ease);
    }
}

function settle() {
    W.forEach(w => {
        const waiting = late["p" + w.key];
        clearTimeout(waiting);
        late["p" + w.key] = 0;
        if (w.busy || waiting) {
            place(w, w.at, euler(w.deg), w.size);
        }
        w.busy = false;
        w.now = null;
    });
}

/* the body, seen from the front: the survivor's right side is on the left. The other side is the same shape mirrored. */
const MID = {
    5: "M60 5C71 5 76 14 75 25C74 35 67 44 60 44C53 44 46 35 45 25C44 14 49 5 60 5Z", 4: "M52.5 42C57 47.500 63 47.500 67.500 42L68.500 53L51.500 53Z", 3: "M50 55L70 55C78 57 84 59 87 63L82 97C70 102 50 102 38 97L33 63C36 59 42 57 50 55Z", 2: "M38.500 100C50 105 70 105 81.500 100L79 125C70 129 50 129 41 125Z", 1: "M40.500 128C50 132 70 132 79.500 128L83.500 147C76 150 66 153 60 159C54 153 44 150 36.500 147Z"
};

const SIDE = [
    "M30 63C22 64 18 71 17 80L14.500 104C18 108 24 108 27.500 105L33 78Z", "M14 107.500C18 111 23 111 27 108.500L22 140C19 142 15 142 12 140Z", "M11.500 143C15 145 19 145 21.500 143L23.500 155C23 163 18 169 14 167.500C9 165 8.500 154 11.500 143Z", "M36 150C44 154 53 157 58 162L56 202C50 206 43 206 39 202Z", "M38.500 205C44 209 51 209 56 205C57 220 55 236 52.500 248C49 250 45.500 250 43 248C39 234 36.500 219 38.500 205Z", "M42.500 251C46 253 50 253 52.500 251L54 262C54 268 50 270.500 43 270.500C35 270.500 33 267 36.500 263Z"
];

function figure() {
    const w = mine();
    document.querySelectorAll("#body path").forEach(c => {
        const b = +c.dataset.b;
        c.classList.toggle("on", !!w && b === w.bone);
        c.classList.toggle("has", W.some(x => x.bone === b));
    });
    $("bname").textContent = w ? boneOf(w.bone).name : "";
}

function fit(d) {
    F = d;
    want = d.pick || "";
    cur = "";
    chosen = buying = "";
    document.documentElement.classList.add("fit");
    $("fit").classList.remove("hide");
    cam = { yaw: 20, pitch: 6, dist: 2.6, z: 0 };
    setTool("look");
    const s = $("body");
    const one = (b, p, m) => '<path data-b="' + b + '" d="' + p + '"' + (m ? ' transform="matrix(-1 0 0 1 120 0)"' : "") + "/>";
    s.innerHTML = Object.entries(MID).map(([b, p]) => one(b, p)).join("") + SIDE.map((p, i) => one([22, 23, 24, 51, 52, 53][i], p) + one([32, 33, 34, 41, 42, 43][i], p, 1)).join("");
    s.querySelectorAll("path").forEach(c => {
        const n = boneOf(+c.dataset.b);
        c.onpointerenter = () => $("bname").textContent = n.name;
        c.onpointerleave = figure;
        c.onclick = () => {
            const w = mine();
            if (!w || n.id === w.bone) {
                return;
            }
            const o = boneOf(w.bone);
            if (n.part !== o.part || n.part === "legs" || n.part === "arms" && (n.at[0] > 0) !== (o.at[0] > 0)) {
                w.at = n.part === "head" ? [0, .02, .25] : n.part === "body" ? [0, -.28, .05] : [n.at[0] > 0 ? .1 : -.1, 0, -.1];
            }
            w.bone = n.id;
            put(true);
            rows();
            face(w);
        };
    });
    adding(false);
}

function unfit() {
    F = null;
    W = [];
    halt();
    for (const k in late) {
        clearTimeout(late[k]);
        late[k] = 0;
    }
    cancelAnimationFrame(anim);
    anim = 0;
    document.documentElement.classList.remove("fit");
    $("fit").classList.add("hide");
}

/* adding: everything there is to wear, tried on before it is bought */
const wearables = () => [...D.wear, ...D.guns.filter(i => i.owned || i.price > 0)].filter(i => !cat || (cat === "gun" ? !thing(i) : i.type === cat)).sort((a, b) => b.owned - a.owned);

function adding(on) {
    $("edit").classList.toggle("hide", on);
    $("add").classList.toggle("hide", !on);
    if (chosen) {
        chosen = "";
        send("try");
    }
    buying = "";
    if (on) {
        $("store").scrollTop = 0;
        store();
    }
    else if (F && mine() && W.length) {
        figure();
    }
}

function store() {
    const c = $("cats");
    c.innerHTML = "";
    [["", "All"], ["object", "Objects"], ["fx", "Effects"], ["gun", "Guns"]].forEach(([k, t]) => {
        const b = document.createElement("button");
        b.textContent = t;
        b.className = k === cat ? "on" : "";
        b.onclick = () => {
            cat = k;
            $("store").scrollTop = 0;
            store();
        };
        c.append(b);
    });
    const p = document.createElement("span");
    p.id = "purse";
    p.textContent = S.coins + " coins";
    c.append(p);
    const g = $("store"), y = g.scrollTop;
    g.innerHTML = "";
    wearables().filter(i => !W.some(w => w.key === i.key)).forEach(i => {
        const e = tile(i, i.owned ? "Yours, put on" : i.price + " coins", i.key === chosen, () => {
            if (W.length >= F.slots) {
                return toast("You wear " + F.slots + " things. Take something off first.");
            }
            if (i.owned) {
                chosen = "";
                return send("wear", i.key, true);
            }
            chosen = i.key;
            send("try", i.key);
            g.querySelectorAll(".s").forEach(x => x.classList.toggle("sel", x === e));
            deal();
        });
        if (i.owned) {
            e.classList.add("own");
        }
        g.append(e);
    });
    g.scrollTop = y;
    deal();
}

function deal() {
    const i = chosen && item(chosen), b = $("db");
    $("deal").classList.toggle("hide", !i);
    if (!i) {
        return;
    }
    $("dn").textContent = i.name;
    const short = i.price - S.coins;
    $("dp").textContent = short > 0 ? "You need " + short + " more coins" : "Trying it on";
    b.disabled = short > 0 || buying === i.key;
    b.textContent = "Buy for " + i.price;
    b.onclick = () => {
        buying = i.key;
        b.disabled = true;
        setTimeout(() => {
            if (buying === i.key) {
                buying = "";
                deal();
            }
        }, 4000);
        send("buy", i.key);
    };
}

/* the shop sent its list again: put on what was just bought */
function bought() {
    if (!F) {
        return;
    }
    const i = buying && item(buying);
    if (i && i.owned) {
        buying = chosen = "";
        return send("wear", i.key, true);
    }
    if (!$("add").classList.contains("hide")) {
        store();
    }
}

function trial(w) {
    if (!F || w.key !== chosen) {
        return;
    }
    const a = flip(axes(boneOf(w.bone)));
    face({ bone: w.bone, at: app(a, w.p) });
}

/* what the server has on the survivor; the thing being dragged keeps its place here */
function worn(l) {
    const had = W.map(w => w.key);
    W = l.map(w => {
        const o = W.find(x => x.key === w.key);
        if (o) {
            return o;
        }
        const a = flip(axes(boneOf(w.bone)));
        return { key: w.key, bone: w.bone, at: app(a, w.p), deg: angles(mul(a, euler(w.r))), size: w.size, base: w.base };
    });
    W.forEach(w => w.start = w.start || JSON.stringify([w.bone, w.at, w.deg, w.size]));
    if (want) {
        const k = want;
        want = "";
        if (W.some(w => w.key === k)) {
            cur = k;
            face(mine());
        }
        else {
            send("wear", k, true);
        }
    }
    else {
        const n = W.find(w => !had.includes(w.key));
        if (n && had.length < W.length && F.seen) {
            cur = n.key;
            chosen = "";
            adding(false);
            face(n);
            setTool("move");
        }
    }
    if (!F.seen && !W.length && !F.pick) {
        adding(true);
    }
    F.seen = true;
    if (!mine()) {
        cur = W.length ? W[0].key : "";
    }
    closet();
    rows();
}

function small(i, on, fn) {
    const t = document.createElement("button"), m = document.createElement("img");
    t.className = "th" + (on ? " on" : "");
    t.title = i.name;
    m.src = pic(i);
    m.alt = i.name;
    t.append(m);
    t.onclick = fn;
    return t;
}

function closet() {
    if (!F) {
        return;
    }
    $("count").textContent = W.length + " of " + F.slots;
    const a = $("wornt");
    a.innerHTML = "";
    for (let n = 0; n < F.slots; n++) {
        const w = W[n];
        if (w) {
            a.append(small(item(w.key), w.key === cur, () => {
                cur = w.key;
                closet();
                rows();
                face(w);
            }));
        }
        else {
            const e = document.createElement("button");
            e.className = "th free";
            e.textContent = "+";
            e.title = "Add something";
            e.onclick = () => adding(true);
            a.append(e);
        }
    }
}

const ROWS = [
    ["Left, right", "at", 0, -.8, .8, .005], ["Back, front", "at", 1, -.8, .8, .005], ["Down, up", "at", 2, -.8, .8, .005], ["Tilt", "deg", 0, -180, 180, 1], ["Roll", "deg", 1, -180, 180, 1], ["Turn", "deg", 2, -180, 180, 1]
];

function rows() {
    const w = mine(), r = $("rows");
    $("adjust").classList.toggle("hide", !w);
    if (!w) {
        return;
    }
    figure();
    r.innerHTML = "";
    const h = document.createElement("b");
    h.textContent = item(w.key).name;
    r.append(h);
    const add = (name, min, max, step, v, show, fn) => {
        const l = document.createElement("label");
        const i = document.createElement("input");
        const o = document.createElement("output");
        i.type = "range";
        i.min = min;
        i.max = max;
        i.step = step;
        i.value = v;
        o.textContent = show(v);
        i.oninput = () => {
            fn(+i.value);
            o.textContent = show(+i.value);
            put();
        };
        l.append(name, i, o);
        r.append(l);
    };
    ROWS.forEach(([n, k, i, a, b, s]) => add(n, a, b, s, w[k][i], v => k === "at" ? Math.round(v * 100) + " cm" : Math.round(v) + "°", v => w[k][i] = v));
    add("Size", Math.max(w.base * .25, item(w.key).type === "fx" ? .1 : 0), w.base * 2.5, w.base * .01, w.size, v => Math.round(v / w.base * 100) + "%", v => w.size = v);
    const d = document.createElement("div"), b = (t, f) => {
        const e = document.createElement("button");
        e.textContent = t;
        e.onclick = f;
        d.append(e);
    };
    b("Undo changes", () => {
        [w.bone, w.at, w.deg, w.size] = JSON.parse(w.start);
        put(true);
        rows();
        face(w);
    });
    b("Take off", () => {
        w.busy = false;
        clearTimeout(late["p" + w.key]);
        send("wear", w.key, false);
    });
    r.append(d);
}

const HINTS = PHONE ? { look: "Drag to look around", move: "Drag to move it", turn: "Drag to turn it" } : {
    look: "Drag to look around", move: "Drag to move it, scroll to zoom", turn: "Drag to turn it, scroll to zoom"
};

function setTool(t) {
    tool = t;
    document.querySelectorAll("#tools button").forEach(b => b.classList.toggle("on", b.dataset.t === t));
    $("hint").textContent = HINTS[t];
}

document.querySelectorAll("#tools button").forEach(b => b.onclick = () => setTool(b.dataset.t));

{
    const g = $("stage");
    let l = null;
    g.oncontextmenu = e => e.preventDefault();
    g.onpointerdown = e => {
        l = [e.clientX, e.clientY, e.button === 2 || !mine() ? "look" : tool];
        g.setPointerCapture(e.pointerId);
        g.classList.add("held");
        halt();
    };
    g.onpointerup = g.onpointercancel = () => {
        if (l && l[2] !== "look") {
            rows();
        }
        l = null;
        g.classList.remove("held");
    };
    g.onpointermove = e => {
        if (!l || !F) {
            return;
        }
        const dx = e.clientX - l[0], dy = e.clientY - l[1], w = mine();
        l[0] = e.clientX;
        l[1] = e.clientY;
        const a = cam.yaw * R, right = [-Math.cos(a), Math.sin(a), 0];
        if (l[2] === "look") {
            cam.yaw += dx * .35;
            cam.pitch = Math.max(-20, Math.min(60, cam.pitch + dy * .25));
            return look();
        }
        if (l[2] === "move") {
            const k = 1.05 * cam.dist / innerHeight;
            w.at = [w.at[0] + right[0] * dx * k, w.at[1] + right[1] * dx * k, w.at[2] - dy * k];
        }
        else {
            w.deg = angles(mul(mul(about([0, 0, 1], dx * .5 * R), about(right, dy * .5 * R)), euler(w.deg)));
        }
        put();
    };
    g.onwheel = e => {
        cam.dist = Math.max(.9, Math.min(3.2, cam.dist * Math.exp(Math.max(-100, Math.min(100, e.deltaY)) * .0012)));
        halt();
        look();
    };
}

$("back").onclick = () => adding(false);

$("zoom").oninput = () => {
    halt();
    cam.dist = +$("zoom").value;
    look();
};

$("done").onclick = () => {
    settle();
    send("unfit");
};
