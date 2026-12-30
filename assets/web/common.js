/* Shared by the lobby and the HUD: messages from admins, and the full screen before a kick or a ban. */
{
    const st = document.createElement("style");
    st.textContent = `#notice{position:absolute;z-index:50;left:50%;top:1.7rem;transform:translateX(-50%);min-width:5.6rem;max-width:10rem;padding:.24rem .34rem;background:rgba(13,15,12,.95);border-top:.05rem solid #d8402b;color:#ece7da;text-align:center;text-shadow:none;animation:drop .35s cubic-bezier(.2,.9,.3,1)}#notice b{display:block;font-size:.26rem}#notice span{display:block;margin-top:.08rem;font-size:.2rem;line-height:1.4;color:#cfc9ba;overflow-wrap:anywhere}@keyframes drop{from{transform:translate(-50%,-.4rem);opacity:0}}
#bye{position:absolute;z-index:60;inset:0;display:grid;place-content:center;padding:.8rem;background:#0b0d0a;color:#ece7da;text-align:center}#bye b{font-size:.7rem;color:#d8402b}#bye span{font-size:.23rem;line-height:1.5;max-width:9rem;overflow-wrap:anywhere}`;
    document.head.append(st);
}

let noticeTimer;

function box(id, a, b) {
    const o = document.getElementById(id);
    if (o) {
        o.remove();
    }
    const d = document.createElement("div");
    const h = document.createElement("b");
    const t = document.createElement("span");
    d.id = id;
    h.textContent = a;
    t.textContent = b;
    d.append(h, t);
    document.body.append(d);
    return d;
}

function notice(a, b) {
    const d = box("notice", a, b);
    clearTimeout(noticeTimer);
    noticeTimer = setTimeout(() => d.remove(), 5000 + b.length * 55);
    const s = new Audio("snd/reveal.ogg");
    s.play().catch(() => { });
}

function farewell(a, b) {
    box("bye", a, b);
}
