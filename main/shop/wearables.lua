-- What survivors can wear and where it sits at first, and GTA's idle pose for the fitting page.
local W = {}
-- id, name, part, joint (x right, y forward, z up from the hips' origin), the bone's x, y and z axes
W.bones = {
    {
        id = 5, name = "Head", part = "head", at = { 0.005, 0.044, 0.635 },
        axes = { 0.1440, 0.1320, 0.9807, -0.0857, 0.9890, -0.1206, -0.9859, -0.0667, 0.1537 },
    },
    {
        id = 4, name = "Neck", part = "head", at = { 0.004, 0.013, 0.537 },
        axes = { 0.0074, 0.3022, 0.9532, 0.0229, 0.9529, -0.3023, -0.9997, 0.0241, 0.0001 },
    },
    {
        id = 3, name = "Chest", part = "body", at = { -0.010, -0.009, 0.212 },
        axes = { 0.0448, 0.0475, 0.9979, -0.0303, 0.9985, -0.0461, -0.9985, -0.0282, 0.0462 },
    },
    {
        id = 2, name = "Belly", part = "body", at = { 0.001, -0.000, 0.023 },
        axes = { -0.0594, -0.0430, 0.9973, -0.0109, 0.9990, 0.0424, -0.9982, -0.0084, -0.0598 },
    },
    {
        id = 1, name = "Hips", part = "body", at = { 0.000, -0.000, 0.023 },
        axes = { -0.0698, -0.0108, 0.9975, -0.0020, 0.9999, 0.0107, -0.9976, -0.0013, -0.0699 },
    },
    {
        id = 22, name = "Right shoulder", part = "arms", at = { 0.193, -0.017, 0.466 },
        axes = { 0.1435, 0.0000, -0.9896, 0.2632, -0.9640, 0.0382, -0.9540, -0.2659, -0.1384 },
    },
    {
        id = 23, name = "Right forearm", part = "arms", at = { 0.235, -0.017, 0.179 },
        axes = { 0.1185, 0.0894, -0.9889, 0.2754, -0.9598, -0.0537, -0.9540, -0.2659, -0.1384 },
    },
    {
        id = 24, name = "Right hand", part = "arms", at = { 0.260, 0.002, -0.032 },
        axes = { 0.0316, -0.1743, -0.9842, -0.9911, -0.1332, -0.0082, -0.1296, 0.9756, -0.1770 },
    },
    {
        id = 32, name = "Left shoulder", part = "arms", at = { -0.172, -0.026, 0.487 },
        axes = { -0.1653, 0.0170, -0.9861, -0.3288, -0.9436, 0.0389, -0.9298, 0.3306, 0.1616 },
    },
    {
        id = 33, name = "Left forearm", part = "arms", at = { -0.216, -0.021, 0.227 },
        axes = { -0.0888, 0.2245, -0.9704, -0.3571, -0.9167, -0.1794, -0.9298, 0.3306, 0.1616 },
    },
    {
        id = 34, name = "Left hand", part = "arms", at = { -0.237, 0.032, -0.004 },
        axes = { -0.1244, 0.2224, -0.9670, 0.8593, -0.4631, -0.2171, -0.4961, -0.8580, -0.1335 },
    },
    {
        id = 51, name = "Right thigh", part = "legs", at = { 0.112, 0.000, 0.031 },
        axes = { -0.0124, 0.1348, -0.9908, 0.1526, 0.9795, 0.1314, 0.9882, -0.1496, -0.0328 },
    },
    {
        id = 52, name = "Right calf", part = "legs", at = { 0.107, 0.062, -0.420 },
        axes = { -0.0609, -0.1876, -0.9804, 0.1405, 0.9708, -0.1945, 0.9882, -0.1496, -0.0328 },
    },
    {
        id = 53, name = "Right foot", part = "legs", at = { 0.077, -0.029, -0.894 },
        axes = { 0.0279, -0.0009, -0.9996, 0.2748, 0.9615, 0.0068, 0.9611, -0.2749, 0.0271 },
    },
    {
        id = 41, name = "Left thigh", part = "legs", at = { -0.112, -0.000, 0.016 },
        axes = { -0.1012, 0.2223, -0.9697, -0.2358, 0.9416, 0.2404, 0.9665, 0.2530, -0.0429 },
    },
    {
        id = 42, name = "Left calf", part = "legs", at = { -0.158, 0.101, -0.426 },
        axes = { 0.0218, -0.2473, -0.9687, -0.2556, 0.9353, -0.2446, 0.9665, 0.2530, -0.0429 },
    },
    {
        id = 43, name = "Left foot", part = "legs", at = { -0.148, -0.019, -0.894 },
        axes = { 0.0348, -0.0031, -0.9994, -0.4127, 0.9107, -0.0172, 0.9102, 0.4130, 0.0304 },
    },
}
W.items = {
    {
        key = "o_captain", name = "Captain's cap", price = 300, kind = "object", model = 2054, size = 1, bone = 5,
        x = 0.169, y = 0.01, z = 0.035, rx = -3.8, ry = 81.1, rz = -7.6,
    },
    {
        key = "o_fieldhat", name = "Field hat", price = 250, kind = "object", model = 2052, size = 1, bone = 5,
        x = 0.138, y = -0.011, z = 0.039, rx = -3.8, ry = 81.1, rz = -7.6,
    },
    {
        key = "o_helmet", name = "Steel helmet", price = 350, kind = "object", model = 2053, size = 1.1, bone = 5,
        x = 0.148, y = -0.011, z = 0.04, rx = -3.8, ry = 81.1, rz = -7.6,
    },
    {
        key = "o_cone", name = "Traffic cone", price = 200, kind = "object", model = 1238, size = 0.5, bone = 5,
        x = 0.343, y = -0.028, z = 0.054, rx = -3.8, ry = 81.1, rz = -7.6,
    },
    {
        key = "o_bucket", name = "Bucket", price = 200, kind = "object", model = 2713, size = 0.8, bone = 5, x = 0.198,
        y = -0.017, z = 0.044, rx = -80.4, ry = 156.5, rz = -120.8,
    },
    {
        key = "o_stag", name = "Stag head", price = 900, kind = "object", model = 1736, size = 0.6, bone = 5,
        x = 0.399, y = 0.008, z = 0.05, rx = 3.8, ry = -81.1, rz = 172.4,
    },
    {
        key = "o_horns", name = "Bull horns", price = 800, kind = "object", model = 6865, size = 0.08, bone = 5,
        x = 0.24, y = 0.002, z = 0.027, rx = 3.8, ry = -81.1, rz = 172.4,
    },
    {
        key = "o_skull", name = "Skull mask", price = 700, kind = "object", model = 1254, size = 1, bone = 5,
        x = 0.109, y = 0.051, z = 0.018, rx = -3.8, ry = 81.1, rz = -7.6,
    },
    {
        key = "o_tiki", name = "Tiki mask", price = 600, kind = "object", model = 1276, size = 0.55, bone = 5,
        x = 0.145, y = 0.032, z = 0.02, rx = -3.8, ry = 81.1, rz = -7.6,
    },
    {
        key = "o_goggles", name = "Night goggles", price = 500, kind = "object", model = 3070, size = 1, bone = 5,
        x = 0.017, y = 0.064, z = 0.004, rx = -3.8, ry = 81.1, rz = -7.6,
    },
    {
        key = "o_cigar", name = "Cigar", price = 150, kind = "object", model = 3044, size = 1, bone = 5, x = 0.098,
        y = 0.291, z = 0.035, rx = -3.8, ry = 81.1, rz = -7.6,
    },
    {
        key = "o_cigarette", name = "Cigarette", price = 100, kind = "object", model = 3027, size = 1, bone = 5,
        x = 0.067, y = 0.216, z = -0.029, rx = 8.8, ry = 86.1, rz = -97.0,
    },
    {
        key = "o_pizzabox", name = "Pizza box", price = 250, kind = "object", model = 1582, size = 0.6, bone = 5,
        x = 0.207, y = -0.007, z = 0.035, rx = -3.8, ry = 81.1, rz = -7.6,
    },
    {
        key = "o_turtle", name = "Turtle shell", price = 900, kind = "object", model = 1609, size = 0.2, bone = 3,
        x = 0.048, y = -0.326, z = 0.033, rx = 2.6, ry = 88.4, rz = -92.6,
    },
    {
        key = "o_dolphin", name = "Dolphin", price = 800, kind = "object", model = 1607, size = 0.1, bone = 3,
        x = 0.077, y = -0.316, z = 0.013, rx = 2.6, ry = 88.4, rz = -92.6,
    },
    {
        key = "o_shark", name = "Shark", price = 1000, kind = "object", model = 1608, size = 0.08, bone = 3, x = 0.064,
        y = -0.347, z = 0.013, rx = 2.6, ry = 88.4, rz = -92.6,
    },
    {
        key = "o_parachute", name = "Parachute pack", price = 400, kind = "object", model = 371, size = 1, bone = 3,
        x = 0.004, y = -0.315, z = 0.01, rx = 1.6, ry = -87.4, rz = 177.3,
    },
    {
        key = "o_jetpack", name = "Broken jetpack", price = 1200, kind = "object", model = 370, size = 1, bone = 3,
        x = 0.016, y = -0.022, z = 0.001, rx = -1.6, ry = 87.4, rz = -2.7,
    },
    {
        key = "o_holdall", name = "Travel bag", price = 300, kind = "object", model = 2919, size = 0.25, bone = 3,
        x = 0.0, y = -0.352, z = 0.006, rx = -1.6, ry = 87.4, rz = -2.7,
    },
    {
        key = "o_moneybag", name = "Money bag", price = 600, kind = "object", model = 1550, size = 0.7, bone = 3,
        x = 0.011, y = -0.349, z = 0.028, rx = -1.6, ry = 87.4, rz = -2.7,
    },
    {
        key = "o_satchel", name = "Radio satchel", price = 350, kind = "object", model = 363, size = 1, bone = 1,
        x = 0.046, y = -0.187, z = -0.282, rx = 86.0, ry = 179.0, rz = -88.3,
    },
    {
        key = "o_vest", name = "Blue vest", price = 400, kind = "object", model = 1242, size = 1.6, bone = 3,
        x = 0.076, y = 0.038, z = 0.009, rx = -1.6, ry = 87.4, rz = -2.7,
    },
    {
        key = "o_extinguisher", name = "Extinguisher", price = 350, kind = "object", model = 366, size = 0.8, bone = 3,
        x = 0.111, y = -0.529, z = -0.028, rx = 86.9, ry = 31.4, rz = 55.9,
    },
    {
        key = "o_surfboard", name = "Surfboard", price = 700, kind = "object", model = 2404, size = 0.65, bone = 3,
        x = 0.192, y = -0.288, z = -0.023, rx = -1.6, ry = 112.4, rz = -2.7,
    },
    {
        key = "o_sunset", name = "Sunset surfboard", price = 700, kind = "object", model = 2406, size = 0.65, bone = 3,
        x = 0.183, y = -0.285, z = 0.068, rx = -1.6, ry = 62.4, rz = -2.7,
    },
    {
        key = "o_boombox", name = "Boombox", price = 500, kind = "object", model = 2226, size = 0.6, bone = 22,
        x = -0.115, y = 0.016, z = -0.034, rx = 72.6, ry = 117.5, rz = 151.4,
    },
    {
        key = "o_bat", name = "Baseball bat", price = 250, kind = "object", model = 336, size = 1, bone = 3, x = 0.299,
        y = -0.272, z = 0.102, rx = -1.6, ry = -127.6, rz = -2.7,
    },
    {
        key = "o_nails", name = "Nailed bat", price = 450, kind = "object", model = 2045, size = 1, bone = 3,
        x = 0.055, y = -0.275, z = -0.005, rx = 42.6, ry = 177.8, rz = -91.2,
    },
    {
        key = "o_katana", name = "Katana", price = 800, kind = "object", model = 339, size = 1, bone = 3, x = 0.393,
        y = -0.283, z = 0.162, rx = -1.6, ry = -127.6, rz = -2.7,
    },
    {
        key = "o_shovel", name = "Shovel", price = 300, kind = "object", model = 337, size = 1, bone = 3, x = -0.108,
        y = -0.243, z = 0.17, rx = -1.6, ry = 122.4, rz = -2.7,
    },
    {
        key = "o_chainsaw", name = "Chainsaw", price = 700, kind = "object", model = 341, size = 0.9, bone = 3,
        x = 0.246, y = -0.346, z = 0.369, rx = -1.6, ry = 132.4, rz = -2.7,
    },
    {
        key = "o_golf", name = "Golf club", price = 200, kind = "object", model = 333, size = 1, bone = 3, x = 0.395,
        y = -0.266, z = 0.217, rx = -1.6, ry = -127.6, rz = -2.7,
    },
    {
        key = "o_cane", name = "Cane", price = 200, kind = "object", model = 326, size = 1, bone = 3, x = 0.449,
        y = -0.26, z = 0.148, rx = -1.6, ry = -127.6, rz = -2.7,
    },
    {
        key = "o_launcher", name = "Rocket tube", price = 1000, kind = "object", model = 360, size = 0.9, bone = 3,
        x = -0.032, y = -0.311, z = 0.009, rx = -1.6, ry = 132.4, rz = -2.7,
    },
    {
        key = "o_briefcase", name = "Briefcase", price = 300, kind = "object", model = 1210, size = 0.8, bone = 34,
        x = 0.247, y = 0.013, z = 0.061, rx = 29.7, ry = 98.8, rz = -171.8,
    },
    {
        key = "o_flowers", name = "Flowers", price = 150, kind = "object", model = 325, size = 0.8, bone = 3,
        x = 0.027, y = -0.264, z = 0.038, rx = -1.6, ry = 107.4, rz = -2.7,
    },
    {
        key = "o_camera", name = "Camera", price = 300, kind = "object", model = 367, size = 0.9, bone = 3, x = -0.012,
        y = 0.162, z = -0.098, rx = 86.9, ry = 31.4, rz = 55.9,
    },
    {
        key = "o_knife", name = "Boot knife", price = 250, kind = "object", model = 335, size = 0.8, bone = 52,
        x = 0.063, y = 0.048, z = 0.032, rx = 8.6, ry = -88.1, rz = -169.1,
    },
    {
        key = "o_spray", name = "Spray can", price = 150, kind = "object", model = 365, size = 0.9, bone = 1,
        x = 0.014, y = 0.033, z = -0.19, rx = -0.1, ry = 94.0, rz = 0.6,
    },
    {
        key = "o_grenade", name = "Dummy grenade", price = 200, kind = "object", model = 342, size = 1, bone = 3,
        x = 0.002, y = 0.184, z = -0.087, rx = -1.6, ry = 87.4, rz = -2.7,
    },
    {
        key = "o_star", name = "Sheriff star", price = 350, kind = "object", model = 1247, size = 0.3, bone = 3,
        x = 0.126, y = 0.227, z = 0.1, rx = -1.6, ry = 87.4, rz = -2.7,
    },
    {
        key = "o_heart", name = "Heart", price = 250, kind = "object", model = 1240, size = 0.5, bone = 3, x = 0.06,
        y = 0.247, z = -0.002, rx = -1.6, ry = 87.4, rz = -2.7,
    },
    {
        key = "o_dollar", name = "Gold dollar", price = 700, kind = "object", model = 1274, size = 0.6, bone = 3,
        x = 0.028, y = 0.247, z = -0.006, rx = -1.6, ry = 87.4, rz = -2.7,
    },
    {
        key = "o_basketball", name = "Basketball", price = 200, kind = "object", model = 1946, size = 0.6, bone = 1,
        x = 0.029, y = -0.003, z = -0.341, rx = -0.1, ry = 94.0, rz = 0.6,
    },
    {
        key = "o_beachball", name = "Beach ball", price = 200, kind = "object", model = 1598, size = 0.6, bone = 3,
        x = 0.031, y = -0.402, z = 0.015, rx = -1.6, ry = 87.4, rz = -2.7,
    },
    {
        key = "o_fish", name = "Reef fish", price = 350, kind = "object", model = 1599, size = 0.5, bone = 22,
        x = -0.162, y = 0.013, z = -0.041, rx = -15.4, ry = 98.3, rz = -180.0,
    },
    {
        key = "o_steak", name = "Steak", price = 200, kind = "object", model = 2804, size = 0.6, bone = 1, x = 0.021,
        y = -0.236, z = -0.003, rx = -4.0, ry = 89.9, rz = -89.4,
    },
    {
        key = "o_pizza", name = "Pizza slice", price = 150, kind = "object", model = 2702, size = 0.9, bone = 3,
        x = 0.109, y = 0.211, z = -0.098, rx = 86.9, ry = 31.4, rz = 55.9,
    },
    {
        key = "o_burger", name = "Mystery burger", price = 150, kind = "object", model = 2703, size = 1, bone = 5,
        x = 0.215, y = 0.002, z = 0.049, rx = 8.8, ry = 86.1, rz = -97.0,
    },
    {
        key = "f_flame", name = "Small flame", price = 800, kind = "fx", fx = FX_FIRE, size = 0.3, bone = 5, x = 0.196,
        y = -0.024, z = 0.031, rx = -3.8, ry = 81.1, rz = -7.6,
    },
    {
        key = "f_blaze", name = "Blaze", price = 1500, kind = "fx", fx = FX_FIRE_MEDIUM, size = 0.4, bone = 3,
        x = 0.09, y = -0.204, z = 0.01, rx = -1.6, ry = 87.4, rz = -2.7,
    },
    {
        key = "f_nitro", name = "Blue jet", price = 1200, kind = "fx", fx = FX_NITRO, size = 0.6, bone = 3, x = -0.009,
        y = -0.2, z = 0.006, rx = -1.6, ry = 87.4, rz = -2.7,
    },
    {
        key = "f_torch", name = "Flame jet", price = 1500, kind = "fx", fx = FX_FLAMETHROWER, size = 0.2, bone = 24,
        x = 0.04, y = -0.006, z = 0.058, rx = 77.3, ry = 143.8, rz = 127.4,
    },
    {
        key = "f_flare", name = "Flare smoke", price = 700, kind = "fx", fx = FX_SMOKE_FLARE, size = 0.4, bone = 3,
        x = 0.09, y = -0.204, z = 0.01, rx = -1.6, ry = 87.4, rz = -2.7,
    },
    {
        key = "f_smoke", name = "Dark smoke", price = 500, kind = "fx", fx = FX_SMOKE, size = 0.3, bone = 3, x = 0.09,
        y = -0.204, z = 0.01, rx = -1.6, ry = 87.4, rz = -2.7,
    },
    {
        key = "f_dust", name = "Dust cloud", price = 400, kind = "fx", fx = FX_HELI_DUST, size = 0.2, bone = 53,
        x = 0.0, y = 0.0, z = 0.0, rx = -16.0, ry = -88.4, rz = 0.1,
    },
    {
        key = "f_fountain", name = "Fountain", price = 900, kind = "fx", fx = FX_WATER_FOUNTAIN, size = 0.2, bone = 5,
        x = 0.196, y = -0.024, z = 0.031, rx = -3.8, ry = 81.1, rz = -7.6,
    },
    {
        key = "f_mist", name = "Cold mist", price = 600, kind = "fx", fx = FX_CAR_WASH, size = 0.3, bone = 3,
        x = -0.007, y = -0.15, z = 0.004, rx = -1.6, ry = 87.4, rz = -2.7,
    },
    {
        key = "f_ripples", name = "Ripples", price = 600, kind = "fx", fx = FX_WATER_RIPPLES, size = 0.5, bone = 53,
        x = -0.02, y = 0.0, z = 0.001, rx = -16.0, ry = -88.4, rz = 0.1,
    },
    {
        key = "f_bleeding", name = "Bleeding", price = 500, kind = "fx", fx = FX_BLOOD, size = 0.4, bone = 3,
        x = 0.006, y = 0.12, z = -0.003, rx = -1.6, ry = 87.4, rz = -2.7,
    },
}
-- where a gun of each type starts
W.guns = {
    pistol = { size = 1, bone = 1, x = -0.091, y = -0.002, z = -0.203, rx = 86.0, ry = -91.0, rz = -88.3 },
    silenced = { size = 1, bone = 1, x = 0.06, y = -0.017, z = -0.233, rx = 86.0, ry = -91.0, rz = -88.3 },
    deagle = { size = 1, bone = 1, x = -0.03, y = -0.003, z = -0.212, rx = 86.0, ry = -91.0, rz = -88.3 },
    shotgun = { size = 1, bone = 3, x = -0.066, y = -0.251, z = -0.008, rx = -1.6, ry = 142.4, rz = -2.7 },
    sawnoff = { size = 1, bone = 3, x = 0.166, y = -0.266, z = 0.132, rx = -1.6, ry = 142.4, rz = -2.7 },
    combat = { size = 1, bone = 3, x = 0.268, y = -0.263, z = 0.249, rx = -1.6, ry = 142.4, rz = -2.7 },
    uzi = { size = 1, bone = 3, x = 0.256, y = -0.27, z = 0.122, rx = -1.6, ry = 142.4, rz = -2.7 },
    tec9 = { size = 1, bone = 3, x = 0.092, y = -0.277, z = 0.035, rx = -1.6, ry = 142.4, rz = -2.7 },
    smg = { size = 1, bone = 3, x = 0.168, y = -0.261, z = 0.183, rx = -1.6, ry = 142.4, rz = -2.7 },
    ak = { size = 1, bone = 3, x = 0.258, y = -0.265, z = 0.182, rx = -1.6, ry = 142.4, rz = -2.7 },
    rifle = { size = 1, bone = 3, x = 0.258, y = -0.259, z = 0.188, rx = -1.6, ry = 142.4, rz = -2.7 },
    country = { size = 1, bone = 3, x = -0.061, y = -0.254, z = 0.0, rx = -1.6, ry = 142.4, rz = -2.7 },
    sniper = { size = 1, bone = 3, x = -0.066, y = -0.26, z = -0.017, rx = -1.6, ry = 142.4, rz = -2.7 },
}
return W
