-- The voices on the radio. Each line plays once per run: speaker, subtitle, seconds, and the sound file when it isn't
-- v_<key>.
local coldwater = {
    intro = {
        "Dispatcher Reyes",
        "This is Dispatcher Reyes, for anyone still in Coldwater. The last trucks left at noon. If you can hear me, you are on your own until the north safe house. I will talk you through it.",
        15.3,
    },
    street = {
        "Dispatcher Reyes",
        "Good. Take Mill Street to the avenue. Keep the noise down. They hear gunfire from blocks away.", 9,
    },
    avenue = {
        "Corporal Dane, recorded",
        "This is Corporal Dane, Ash Avenue checkpoint. If anyone gets this, we lost the line. We lost everything. Do not trust the barricades.",
        12.4,
    },
    avenue2 = {
        "Dispatcher Reyes",
        "That message has been looping for six days. The hospital is your way through. My sister works there. Worked there.",
        9.9,
    },
    hospital = {
        "Dispatcher Reyes",
        "Saint Agnes. This is where it started. Patients on the third floor, asking for water. By morning there was no third floor staff.",
        12,
    },
    depot = {
        "Dispatcher Reyes",
        "The depot gate runs on power. There is a generator in the far corner. It is loud. Every one of them will come. Get ready first.",
        11.3,
    },
    hold = { "Dispatcher Reyes", "It is running! The gate is slow. Hold on, hold on, do not let them near you!", 6.4 },
    half = { "Dispatcher Reyes", "Half way! Something big is moving in the yard. Shoot it. Keep shooting it!", 6.2 },
    gate = { "Dispatcher Reyes", "The gate is open! Run! Go, go, go!", 4.5 },
    safe = {
        "Dispatcher Reyes",
        "You made it. I can see your light from here. Did you find anyone called Elena at the hospital? No. No, I did not think so. Get some rest.",
        16.4,
    },
    wipe = { "Dispatcher Reyes", "Hello? Anyone? Please answer.", 5.9 },
    down = { "Dispatcher Reyes", "One of you is down. Do not leave them there.", 4 },
    brute = { "Dispatcher Reyes", "That sound. That is a brute. Do not let it corner you!", 4.8 },
}
local harrow = {
    intro = {
        "Dispatcher Reyes",
        "Reyes again. The road north is gone, so you are taking the old rail line, through Harrow Cut. There is a lock house across the water with a light on. That is where you are going.",
        14, "h_intro",
    },
    street = {
        "Dispatcher Reyes",
        "Lantern Street runs straight to the station. Hollis Arms is on your left. The owner won't mind any more.", 8,
        "h_street",
    },
    station = {
        "Station loudspeaker",
        "The seventeen forty service to Weir is delayed. Please stay behind the yellow line. Please stay behind the yellow line.",
        9, "h_station",
    },
    tunnel = {
        "Dispatcher Reyes", "There is a train stuck in that tunnel. It was full. If you hear knocking, keep walking.",
        7, "h_tunnel",
    },
    yard = {
        "Dispatcher Reyes",
        "You made it through. The church is your way down to the water. Father Corwin tied its door to the bell. Once you open it, everything in Harrow knows where you are.",
        12, "h_yard",
    },
    bell = {
        "Dispatcher Reyes", "I can hear it from here! Get inside, stay inside, and hold them off until it stops!", 6,
        "h_bell",
    },
    fuel = {
        "Dispatcher Reyes",
        "It stopped. Good. Now the bridge. It is up, and its engine is dry. There should be fuel cans around the cottages and the docks. Carry them to the engine, one at a time.",
        12, "h_fuel",
    },
    docks = {
        "Dispatcher Reyes",
        "The engine is the yellow machine on the quay, next to the bridge. You will see the towers.", 6, "h_docks",
    },
    hold = { "Dispatcher Reyes", "She is running! That deck comes down slowly. Hold the quay!", 5, "h_hold" },
    half = {
        "Dispatcher Reyes", "Half way down! Something big is coming along the water. Do not let it corner you!", 6,
        "h_half",
    },
    gate = { "Dispatcher Reyes", "The bridge is down! Get across! Look for the green light!", 5, "h_gate" },
    safe = {
        "Dispatcher Reyes",
        "Shut the door. Breathe. You know, I counted. You are the first ones to cross that bridge in nine days. Tomorrow we find you a boat.",
        11, "h_safe",
    },
    wipe = coldwater.wipe,
    down = coldwater.down,
    brute = coldwater.brute,
}
return { coldwater = coldwater, harrow = harrow }
