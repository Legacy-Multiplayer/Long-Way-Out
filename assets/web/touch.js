const $ = i => document.getElementById(i);
const all = [...document.querySelectorAll("button")];
const send = (n, ...a) => window.legacy && window.legacy.triggerServerEvent ? (window.legacy.triggerServerEvent("lwo:" + n, ...a), true) : false;
let text = "", trapped = false;

(function hello(n) {
    if (!send("pad") && n < 40) {
        setTimeout(() => hello(n + 1), 250);
    }
})(0);

function draw() {
    const u = $("use");
    u.firstChild.textContent = trapped ? "Break free" : text || "Use";
    u.classList.toggle("on", trapped || !!text);
}

/* the same calls the HUD gets */
function prompt(t, can) {
    text = can ? t : "";
    draw();
}

function pinned(on) {
    trapped = on;
    draw();
}

function state(s) {
    all.forEach(b => b.classList.toggle("hide", (b.id === "lobby") !== (s === "dead")));
    if (s !== "up") {
        trapped = false;
    }
    draw();
}

function me(hp, medkit, pills, kills, coins, bomb) {
    Object.entries({ medkit, pills, bomb }).forEach(([k, n]) => {
        const b = document.querySelector('[data-e="' + k + '"]');
        b.classList.toggle("none", !n);
        b.lastChild.textContent = n || "";
    });
}

all.forEach(b => {
    const e = b.dataset.e;
    b.onpointerdown = v => {
        v.preventDefault();
        if (b.id === "lobby") {
            return;
        }
        try {
            b.setPointerCapture(v.pointerId);
        }
        catch (_) { }
        b.id === "use" ? send("use", true) : send(e);
    };
});

$("use").onpointerup = $("use").onpointercancel = () => send("use", false);
$("lobby").onclick = () => send("leave");
