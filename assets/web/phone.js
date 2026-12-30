/* Loaded first by every page. Sizes are in rem: a hundredth of the screen's height is .1rem on a computer; a phone gets
   the same page bigger. Only the Android client's own browser says it is Android. */
const PHONE = /Android/i.test(navigator.userAgent);

document.documentElement.classList.toggle("touch", PHONE);

/* The phone's keyboard covers the lower half: what is typed in moves above it. */
if (PHONE) {
    const typed = e => e && e.matches && e.matches("input:not([type=range]),textarea");
    addEventListener("focusin", e => {
        if (!typed(e.target)) {
            return;
        }
        document.body.style.transform = "";
        const r = e.target.getBoundingClientRect(), over = r.bottom - innerHeight * .3;
        if (over > 0) {
            document.body.style.transform = "translateY(" + -over + "px)";
        }
    });
    addEventListener("focusout", () => setTimeout(() => {
        if (!typed(document.activeElement)) {
            document.body.style.transform = "";
        }
    }, 60));
    addEventListener("pointerdown", e => {
        const a = document.activeElement;
        if (typed(a) && !typed(e.target)) {
            setTimeout(() => a.blur(), 0);
        }
    });
}
