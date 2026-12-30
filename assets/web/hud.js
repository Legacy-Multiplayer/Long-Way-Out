// Item icons, drawn by hand on a 48 x 48 (items) or 96 x 32 (guns) grid.
const ICONS = {
    medkit: '<path d="M17 9h14v6h11v26H6V15h11zm3 3v3h8v-3z"/><path fill="#d8402b" d="M21 20h6v5h5v6h-5v5h-6v-5h-5v-6h5z"/>',
    pills: '<path d="M14 5h20v8H14z"/><path d="M12 15h24v28H12z" opacity=".85"/><path fill="#d8402b" d="M12 22h24v12H12z"/>',
    bomb: '<path d="M12 18h7v24h-7zm8.500 0h7v24h-7zm8.500 0h7v24h-7z"/><path fill="#d8402b" d="M10 25h28v4H10z"/><path d="M23 17c0-8 6-10 12-8l-1 3c-4-1-8 0-8 5z"/><circle cx="36" cy="9" r="3" fill="#f0c040"/>',
    ammo: '<path d="M9 22h7v20H9zm11.500 0h7v20h-7zM32 22h7v20h-7z" opacity=".85"/><path fill="#c98a2f" d="M9 20c0-7 2-11 3.500-13C14 9 16 13 16 20zm11.500 0c0-7 2-11 3.500-13 1.500 2 3.500 6 3.500 13zM32 20c0-7 2-11 3.500-13C37 9 39 13 39 20z"/>',
    watch: '<path d="M17 4h14l1 9H16zM16 35h16l-1 9H17z" opacity=".7"/><circle cx="24" cy="24" r="13" fill="#d9b04a"/><circle cx="24" cy="24" r="9.500" fill="#161914"/><path d="M23 17h2v7l5 3-1 2-6-4z"/>',
    ring: '<path fill="#d9b04a" fill-rule="evenodd" d="M24 16a14 14 0 1 0 .01 0zm0 5a9 9 0 1 1-.01 0z"/><path d="M18 6h12l4 5-10 9-10-9z"/>',
    cash: '<path fill="#6f8f52" d="M4 13h40v22H4z"/><circle cx="24" cy="24" r="7" fill="#1b1f19"/><path d="M23 19h2v10h-2z"/>',
    camera: '<path d="M5 14h9l3-5h14l3 5h9v26H5z"/><circle cx="24" cy="27" r="9" fill="#161914"/><circle cx="24" cy="27" r="5" fill="#6fa0c4"/>',
    gold: '<path fill="#d9b04a" d="M14 15h20l9 20H5z"/><path fill="#f3d47a" d="M14 15h20l2 5H12z"/>',
    note: '<path fill="#d8cfb4" d="M9 5h23l8 8v30H9z"/><path stroke="#6b6350" stroke-width="2" d="M14 18h20M14 24h20M14 30h13" fill="none"/>',
    bag: '<path d="M17 10a7 7 0 0 1 14 0h-3a4 4 0 0 0-8 0zM11 12h26v30H11z"/><path fill="#161914" d="M16 26h16v2H16zm0 4h16v8H16z"/>'
};

function icon(k) {
    return '<svg viewBox="0 0 48 48">' + (ICONS[k] || "") + "</svg>";
}

const art = i => i.img ? '<img src="icons/' + i.img + '.png" alt="">' : icon(i.k);
const $ = i => document.getElementById(i);
const show = (i, on) => $(i).classList.toggle("hide", !on);
const send = (n, ...a) => window.legacy && window.legacy.triggerServerEvent ? (window.legacy.triggerServerEvent("lwo:" + n, ...a), true) : false;
let T, RT, touch = PHONE, vol = .8, L = null, pick = -1, seen = 0, hpNow = 100, beat;

(function hud(n) {
    if (!send("hud") && n < 40) {
        setTimeout(() => hud(n + 1), 250);
    }
})(0);

/* sound */
const loops = {}, live = [];

function snd(n, v, loop) {
    if (loop && loops[n]) {
        loops[n].v = v;
        loops[n].volume = v * vol;
        return;
    }
    const a = new Audio("snd/" + n + ".ogg");
    a.v = v;
    a.volume = Math.min(1, v * vol);
    a.loop = !!loop;
    if (loop) {
        loops[n] = a;
    }
    else {
        if (live.length > 18) {
            const o = live.shift();
            o.pause();
        }
        live.push(a);
        a.onended = () => {
            const i = live.indexOf(a);
            if (i >= 0) {
                live.splice(i, 1);
            }
        };
    }
    const p = a.play();
    if (p) {
        p.catch(() => { });
    }
}

function hush(n) {
    const a = loops[n];
    if (!a) {
        return;
    }
    delete loops[n];
    const f = setInterval(() => {
        if (a.volume > .06) {
            a.volume -= .06;
        }
        else {
            a.pause();
            clearInterval(f);
        }
    }, 50);
}

function level(n, v) {
    if (loops[n]) {
        loops[n].v = v;
        loops[n].volume = v * vol;
    }
}

function volume(v) {
    vol = v / 100;
    for (const n in loops) {
        loops[n].volume = loops[n].v * vol;
    }
}

let V;

function radio(k, who, text, ms) {
    if (V) {
        V.pause();
    }
    V = new Audio("snd/v_" + k + ".ogg");
    V.volume = Math.min(1, vol * 1.1);
    const p = V.play();
    if (p) {
        p.catch(() => { });
    }
    $("r1").textContent = who;
    $("r2").textContent = text;
    show("radio", true);
    clearTimeout(RT);
    RT = setTimeout(() => show("radio", false), ms + 600);
}

/* loading */
const TIPS = [
    "Search crates, bags and cabinets. The better guns are further in.", "A head shot kills any ordinary zombie.", "Screamers call a horde. Kill them before they see you.", "Bloaters burst. Shoot them far away from your team.", "If a stalker pins you, a teammate can pull it off. Alone, tap " + (PHONE ? "Break free." : "E."), "A pipe bomb draws every zombie around it.", "Valuables only pay out if you carry them to the safe house."
];

$("f2").textContent = TIPS[Math.random() * TIPS.length | 0];

function loading(n) {
    if (!$("full").className) {
        $("fi").style.width = n + "%";
    }
}

function begin() {
    show("full", false);
    show("play", true);
}

/* status */
let GN = 0, GT;

function place(n, img) {
    $("f1").textContent = n;
    $("full").style.backgroundImage = "url(img/" + img + ".jpg)";
}

function goal(a, b, left, total, until, n, of) {
    $("g1").textContent = a;
    $("g2").textContent = b;
    show("time", left >= 0);
    $("until").textContent = until;
    $("tm").textContent = Math.floor(left / 60) + ":" + String(left % 60).padStart(2, "0");
    if (total > 0) {
        $("tb").style.width = 100 - left / total * 100 + "%";
    }
    if (n === GN) {
        return;
    }
    GN = n;
    const s = $("steps");
    s.innerHTML = "";
    for (let i = 1; i <= of; i++) {
        const e = document.createElement("i");
        e.className = i < n ? "done" : i === n ? "on" : "";
        s.append(e);
    }
    const w = $("new");
    w.querySelector("small").textContent = "Objective " + n + " of " + of;
    w.querySelector("b").textContent = a;
    w.classList.add("up");
    clearTimeout(GT);
    GT = setTimeout(() => w.classList.remove("up"), 4200);
    snd("reveal", .6);
}

/* how far it still is along the green line on the radar */
function guide(far) {
    show("way", far !== undefined);
    if (far === undefined) {
        return;
    }
    $("metres").textContent = far + " m";
}

function kit(i, n) {
    $(i).classList.toggle("none", !n);
    $(i).querySelector("em").textContent = n || "";
}

function me(hp, med, pills, kills, coins, bombs) {
    hpNow = hp;
    $("h").textContent = hp;
    $("hb").style.width = hp + "%";
    const low = hp <= 30 && hp > 0;
    $("hp").className = low ? "low" : "";
    kit("mk", med);
    kit("pl", pills);
    kit("bo", bombs);
    $("count").textContent = kills + (kills === 1 ? " kill" : " kills") + (coins >= 0 ? "  +" + coins + " coins" : "");
    if (low && !beat) {
        beat = setInterval(() => snd("heartbeat", .9), 950);
    }
    if (!low && beat) {
        clearInterval(beat);
        beat = 0;
    }
}

/* the gun in hand, in the look the player bought, and what is in it */
let clipWas = 0;

function gun(name, img, q) {
    show("gun", !!name);
    if (!name) {
        return;
    }
    const g = $("gi");
    $("gn").textContent = name;
    $("gn").className = "t" + q;
    g.src = "icons/" + img + ".png";
    g.classList.remove("in");
    void g.offsetWidth;
    g.classList.add("in");
    $("clip").textContent = $("rest").textContent = "";
    clipWas = 0;
}

function ammo(clip, rest, size, busy) {
    const c = $("clip"), r = $("rest");
    c.textContent = busy ? "…" : clip;
    r.textContent = rest < 0 ? "/ ∞" : "/ " + rest;
    c.classList.toggle("low", !busy && (size > 2 ? clip <= size / 4 : clip === 0));
    r.classList.toggle("low", rest === 0);
    if (clip < clipWas) {
        c.classList.remove("kick");
        void c.offsetWidth;
        c.classList.add("kick");
    }
    clipWas = clip;
}

function team(l) {
    const t = $("team");
    t.innerHTML = "";
    l.forEach(p => {
        const d = document.createElement("div");
        const n = document.createElement("p");
        const a = document.createElement("span");
        const c = document.createElement("span");
        const b = document.createElement("div");
        const i = document.createElement("i");
        d.className = "p " + (p.st === "down" ? "down" : p.st === "dead" ? "dead" : "");
        a.textContent = p.name;
        c.textContent = p.st === "down" ? "Down" : p.st === "dead" ? "Dead" : p.hp;
        n.append(a, c);
        b.className = "bar";
        i.style.width = p.hp + "%";
        b.append(i);
        d.append(n, b);
        t.append(d);
    });
}

function prompt(t, can) {
    /* on a phone the button itself says what it does */
    show("use", !!t && !(touch && can));
    if (t) {
        $("pt").textContent = t;
        show("e", can);
    }
}

function progress(ms) {
    const b = $("pb");
    $("prog").style.visibility = ms ? "visible" : "hidden";
    b.style.transition = "none";
    b.style.width = "0";
    if (ms) {
        requestAnimationFrame(() => requestAnimationFrame(() => {
            b.style.transition = "width " + ms + "ms linear";
            b.style.width = "100%";
        }));
    }
}

function state(s) {
    show("downed", s === "down");
    show("state", s === "down" || s === "dead");
    show("st", false);
    $("s1").textContent = s === "down" ? "You're down" : "You're dead";
    $("s2").textContent = s === "down" ? "Hold on. A teammate can help you up." : "You come back at the next checkpoint.";
}

function pinned(on) {
    show("downed", on);
    show("state", on);
    show("st", on);
    $("sb").style.width = "0";
    $("s1").textContent = "It's on top of you!";
    $("s2").textContent = touch ? "Keep tapping Break free" : "Tap E to break free";
}

function struggle(n) {
    $("sb").style.width = n + "%";
}

function flash(i, ms, o) {
    const b = $(i);
    b.style.transition = "none";
    b.style.opacity = o;
    requestAnimationFrame(() => requestAnimationFrame(() => {
        b.style.transition = "opacity " + ms + "ms ease-in";
        b.style.opacity = 0;
    }));
}

/* a red arc on the side a hit came from, stronger the harder it was */
let grunt = 0;

function hurt(turn, amount = 10) {
    const hard = Math.min(1, .4 + amount / 30);
    flash("blood", 700, hard);
    if (turn != null) {
        const f = $("from"), s = document.createElement("div");
        s.innerHTML = '<svg viewBox="0 0 100 100"><path d="M31 9.500A45 45 0 0 1 69 9.500"/></svg>';
        const a = s.firstChild;
        a.style.transform = "rotate(" + turn + "deg)";
        f.append(a);
        while (f.children.length > 4) {
            f.firstChild.remove();
        }
        a.animate([{ opacity: hard }, { opacity: hard, offset: .4 }, { opacity: 0 }], 1100).onfinish = () => a.remove();
    }
    const n = Date.now();
    if (n - grunt > 900) {
        grunt = n;
        snd("hurt" + (1 + Math.random() * 3 | 0), .7);
    }
}

function shake() {
    const a = $("all");
    a.classList.remove("shake");
    void a.offsetWidth;
    a.classList.add("shake");
}

function slime() {
    flash("slime", 6500, 1);
    shake();
}

function toast(t) {
    const e = $("toast");
    e.textContent = t;
    e.style.opacity = 1;
    clearTimeout(T);
    T = setTimeout(() => e.style.opacity = 0, 3200);
}

/* team radio */
let onAir = "", wasMuted = false;

document.querySelectorAll("#ht .sig i").forEach((b, i) => b.style.animationDelay = -i * .13 + "s");

function talk(l) {
    const h = $("ht"), me = l.some(x => x[1]), now = l.length ? me ? "tx" : "rx" : "";
    h.classList.toggle("up", !!l.length);
    h.classList.toggle("tx", me);
    h.classList.toggle("rx", now === "rx");
    if (now) {
        $("mode").textContent = me ? "SEND" : "RECEIVE";
        $("names").innerHTML = "";
        l.sort((a, b) => b[1] - a[1]).slice(0, 3).forEach(x => {
            const d = document.createElement("div");
            d.textContent = x[1] ? "You" : x[0];
            $("names").append(d);
        });
    }
    else {
        $("mode").textContent = "READY";
    }
    if (now !== onAir) {
        if (now && !onAir) {
            snd("radio_on", .55);
        }
        else if (!now) {
            snd("radio_off", .5);
        }
        onAir = now;
    }
}

function mute(on) {
    $("ho").textContent = on ? "Muted by an admin" : "Hold to talk";
    $("hold").classList.toggle("muted", on);
    $("hold").querySelector("kbd").classList.toggle("hide", on || touch);
}

function admin(on) {
    show("ta", on);
}

/* looting */
function info(i) {
    $("info").innerHTML = "";
    const it = i && i !== "?" ? i : null;
    if (it) {
        const b = document.createElement("b"), s = document.createElement("span");
        b.textContent = it.name;
        s.textContent = it.info;
        $("info").append(b, s);
    }
}

function slot(it, box, i, fresh) {
    const d = document.createElement("div");
    d.className = "slot";
    if (it === "?") {
        d.classList.add(i === box ? "wait" : "later");
    }
    else if (it) {
        d.classList.add("full", "t" + it.tier);
        if (fresh) {
            d.classList.add("new");
        }
        d.innerHTML = art(it);
        if (it.img) {
            d.classList.add("arm");
        }
        d.onpointerenter = () => info(it);
    }
    return d;
}

function loot(o) {
    const open = !L;
    L = o;
    show("loot", true);
    show("play", false);
    show("box", !!o.title);
    $("bt").textContent = o.title;
    const n = o.slots.filter(x => x !== "?").length, g = $("bg");
    g.innerHTML = "";
    if (open) {
        seen = n;
    }
    $("bs").textContent = n < o.slots.length ? "Searching…" : o.slots.some(Boolean) ? touch ? "Tap to take" : "Click to take" : "Empty";
    o.slots.forEach((it, i) => {
        const d = slot(it, n, i, i === n - 1 && n > seen);
        if (it && it !== "?") {
            d.onclick = () => send("take", i + 1);
        }
        g.append(d);
    });
    seen = n;
    const m = $("mg");
    m.innerHTML = "";
    if (!o.bag[pick]) {
        pick = -1;
    }
    o.bag.forEach((it, i) => {
        const d = slot(it, -1, i);
        if (it) {
            d.onclick = () => {
                pick = i;
                loot(L);
                info(it);
            };
        }
        if (i === pick) {
            d.style.background = "#3b4336";
        }
        m.append(d);
    });
    $("bc").textContent = o.bag.filter(Boolean).length + " of " + o.bag.length;
    $("lu").disabled = !(pick >= 0 && o.bag[pick].use);
    $("ld").disabled = pick < 0;
    ["lu", "ld"].forEach(b => $(b).style.opacity = $(b).disabled ? .35 : 1);
    $("guns").innerHTML = "";
    o.guns.filter(Boolean).forEach(w => {
        const g = document.createElement("div");
        g.className = "held t" + w.tier;
        g.innerHTML = art(w) + "<div><b></b><span></span></div>";
        g.querySelector("b").textContent = w.name;
        g.querySelector("span").textContent = w.info;
        $("guns").append(g);
    });
}

function lootClose() {
    L = null;
    pick = -1;
    show("loot", false);
    show("paper", false);
    show("play", true);
    info();
}

$("lu").onclick = () => pick >= 0 && send("useslot", pick + 1);
$("ld").onclick = () => pick >= 0 && send("drop", pick + 1);
$("lx").onclick = () => send("lootclose");

function note(t, x, n, all) {
    const p = $("paper");
    p.innerHTML = "<b></b><div></div><small></small>";
    p.querySelector("b").textContent = t;
    p.querySelector("div").textContent = x;
    p.querySelector("small").textContent = "Note " + n + " of " + all + (touch ? ". Tap to put it away." : ". Click to put it away.");
    show("paper", true);
}

$("paper").onclick = () => show("paper", false);

addEventListener("keydown", e => {
    if (!L || e.repeat) {
        return;
    }
    if (!$("paper").classList.contains("hide")) {
        return show("paper", false);
    }
    if (["Escape", "e", "E", "i", "I"].includes(e.key)) {
        e.preventDefault();
        send("lootclose");
    }
});

/* endings */
function full(c, a, b, img) {
    const f = $("full");
    f.className = c;
    f.style.backgroundImage = img ? "url(img/" + img + ".jpg)" : "none";
    $("f1").textContent = a;
    $("f2").textContent = b;
    show("fb", false);
    show("ft", false);
    show("sum", false);
    show("play", false);
    show("full", true);
}

function wiped(t) {
    full("lost", "Nobody made it", t);
}

function ended() {
    $("full").className = "";
    begin();
}

function won(r) {
    full("won", "You made it out", r.map + ", " + r.level, r.img);
    const s = $("sum");
    s.innerHTML = "";
    [
        [Math.floor(r.time / 60) + ":" + String(r.time % 60).padStart(2, "0"), "time"], [r.coins >= 0 ? "+" + r.coins : "none", "coins"], ["+" + r.loot, "from valuables"], [r.notes + "/" + r.allNotes, "notes found"]
    ].forEach(([a, b]) => {
        const d = document.createElement("div");
        const x = document.createElement("b");
        const y = document.createElement("span");
        x.textContent = a;
        y.textContent = b;
        d.append(x, y);
        s.append(d);
    });
    show("sum", true);
    const t = $("ft");
    t.innerHTML = "";
    show("ft", true);
    r.list.sort((a, b) => b.kills - a.kills).forEach(p => {
        const w = t.insertRow();
        w.insertCell().textContent = p.name;
        w.insertCell().textContent = p.alive ? "Survived" : "Died";
        w.insertCell().textContent = p.kills + " kills";
    });
}

/* input */
function keys() {
    ["mk", "pl", "bo", "ba"].forEach((i, n) => {
        $(i).insertAdjacentHTML("beforeend", icon(["medkit", "pills", "bomb", "bag"][n]));
    });
    show("phone", touch);
    $("ht").classList.toggle("left", touch);
    $("hold").classList.toggle("left", touch);
}

keys();
$("tl").onclick = () => send("leave");
$("ta").onclick = () => send("admin");
$("leave").onclick = () => send("leave");
