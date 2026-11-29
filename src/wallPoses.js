/**
 * Standalone 8th Game "벽 뚫기!" (Wall Smash / Hole in the Wall)
 * 52-Pose Parametric Engine:
 *  1) 52 distinct poses (Tier 1 Easy: 18, Tier 2 Normal: 20, Tier 3 Fun-Wild: 14) + quietMode safe substitution
 *  2) Open-Bottom Floor-Cutout polygon generator (ALWAYS opens cleanly down to y = wallBottom!)
 *  3) Real-time 14-joint pose evaluator (+ devMode pointer fallback + 2P Co-op evaluator)
 *  4) Live DancePuppetRig 6-part pose adapter (0 extra PNGs for all 52 poses!)
 */

function clamp(v, lo, hi) {
  return v < lo ? lo : v > hi ? hi : v;
}

/**
 * PoseSpec parameters (in canonical body coordinates):
 *   armL: left arm elevation angle in degrees from straight down (0=down, 45=low-out, 90=T-out, 135=high-V, 170=straight-up, -25=across-chest)
 *   armR: right arm elevation angle in degrees from straight down (same convention, mirrored to right)
 *   elbowL / elbowR: 0 = straight arm, 1 = bent 90 deg (crab/robot/rabbit/trex)
 *   lean: torso sideways lean (-1 = strong left, 0 = upright, +1 = strong right)
 *   shiftX: whole-body horizontal dodge offset inside wall (-0.28..+0.28 of wall width)
 *   crouch: squat depth (0 = standing tall, 0.5 = half squat, 1.0 = deep frog/ball crouch)
 *   legSpread: stance width (0.18 = narrow, 0.55 = normal, 1.0 = wide starfish/sumo)
 *   legLift: -1 = lift left foot (flamingo L), 0 = both grounded, +1 = lift right foot (flamingo R)
 *   check: evaluator rule key
 *   quietUnsafe: true if jump/stomp pose that should be auto-substituted in quietMode
 */
export const WALL_POSES = [
  // =========================================================================
  // TIER 1: 쉬움 (Easy — 18 poses, Waves 1–3, instant visual recognition)
  // =========================================================================
  { id: "w01_giraffe",      tier: 1, name: "기린 만세",        cue: "두 팔을 하늘로 쭉!",        armL: 168, armR: 168, elbowL: 0, elbowR: 0, lean: 0,     shiftX: 0,     crouch: 0,    legSpread: 0.38, legLift: 0,  check: "both_up" },
  { id: "w02_v_victory",    tier: 1, name: "V자 승리",         cue: "양팔로 크게 V자!",           armL: 138, armR: 138, elbowL: 0, elbowR: 0, lean: 0,     shiftX: 0,     crouch: 0,    legSpread: 0.48, legLift: 0,  check: "v_up" },
  { id: "w03_eagle_t",      tier: 1, name: "독수리 T자",       cue: "두 팔을 양옆으로 활짝!",     armL: 92,  armR: 92,  elbowL: 0, elbowR: 0, lean: 0,     shiftX: 0,     crouch: 0,    legSpread: 0.42, legLift: 0,  check: "t_pose" },
  { id: "w04_plane_l",      tier: 1, name: "비행기 왼쪽 기울기", cue: "팔 벌리고 왼쪽으로 기울기!", armL: 72,  armR: 112, elbowL: 0, elbowR: 0, lean: -0.55, shiftX: -0.05, crouch: 0,    legSpread: 0.45, legLift: 0,  check: "lean_l_arms" },
  { id: "w05_plane_r",      tier: 1, name: "비행기 오른쪽 기울기", cue: "팔 벌리고 오른쪽으로 기울기!", armL: 112, armR: 72, elbowL: 0, elbowR: 0, lean: 0.55,  shiftX: 0.05,  crouch: 0,    legSpread: 0.45, legLift: 0,  check: "lean_r_arms" },
  { id: "w06_frog",         tier: 1, name: "개구리 웅크리기",   cue: "바닥으로 쏙 웅크리기!",      armL: 48,  armR: 48,  elbowL: 0.6, elbowR: 0.6, lean: 0,   shiftX: 0,     crouch: 0.92, legSpread: 0.78, legLift: 0,  check: "squat" },
  { id: "w07_small_ball",   tier: 1, name: "작은 공 웅크리기",  cue: "동그랗게 작아져요!",         armL: 18,  armR: 18,  elbowL: 0.8, elbowR: 0.8, lean: 0,   shiftX: 0,     crouch: 1.0,  legSpread: 0.34, legLift: 0,  check: "squat" },
  { id: "w08_rocket_l",     tier: 1, name: "왼팔 하늘 로켓",    cue: "왼팔만 하늘로 쭉!",          armL: 168, armR: 22,  elbowL: 0, elbowR: 0, lean: 0.08,  shiftX: 0,     crouch: 0,    legSpread: 0.42, legLift: 0,  check: "left_up_only" },
  { id: "w09_rocket_r",     tier: 1, name: "오른팔 하늘 로켓",  cue: "오른팔만 하늘로 쭉!",        armL: 22,  armR: 168, elbowL: 0, elbowR: 0, lean: -0.08, shiftX: 0,     crouch: 0,    legSpread: 0.42, legLift: 0,  check: "right_up_only" },
  { id: "w10_poke_l",       tier: 1, name: "왼팔 옆 찌르기",    cue: "왼팔을 옆으로 쭉!",          armL: 92,  armR: 16,  elbowL: 0, elbowR: 0, lean: -0.1,  shiftX: -0.04, crouch: 0,    legSpread: 0.40, legLift: 0,  check: "left_side" },
  { id: "w11_poke_r",       tier: 1, name: "오른팔 옆 찌르기",  cue: "오른팔을 옆으로 쭉!",        armL: 16,  armR: 92,  elbowL: 0, elbowR: 0, lean: 0.1,   shiftX: 0.04,  crouch: 0,    legSpread: 0.40, legLift: 0,  check: "right_side" },
  { id: "w12_penguin_a",    tier: 1, name: "펭귄 A자",         cue: "양팔 아래로 살짝 A자!",      armL: 42,  armR: 42,  elbowL: 0, elbowR: 0, lean: 0,     shiftX: 0,     crouch: 0.08, legSpread: 0.36, legLift: 0,  check: "penguin_a" },
  { id: "w13_narrow_door",  tier: 1, name: "차렷 좁은 문",      cue: "팔을 몸에 딱 붙이고 차렷!",  armL: 8,   armR: 8,   elbowL: 0, elbowR: 0, lean: 0,     shiftX: 0,     crouch: 0,    legSpread: 0.22, legLift: 0,  check: "narrow_stand" },
  { id: "w14_head_heart",   tier: 1, name: "머리 위 하트",      cue: "머리 위로 크게 하트!",       armL: 152, armR: 152, elbowL: 0.85, elbowR: 0.85, lean: 0, shiftX: 0,    crouch: 0,    legSpread: 0.40, legLift: 0,  check: "heart_above" },
  { id: "w15_rabbit_ears",  tier: 1, name: "토끼 귀 쫑긋",      cue: "머리 위 두 손 귀 쫑긋!",    armL: 162, armR: 162, elbowL: 0.75, elbowR: 0.75, lean: 0, shiftX: 0,    crouch: 0.08, legSpread: 0.38, legLift: 0,  check: "rabbit_ears" },
  { id: "w16_head_l_hip_r", tier: 1, name: "왼손 머리·오른손 허리", cue: "왼손은 머리! 오른손은 허리!", armL: 148, armR: 46, elbowL: 0.75, elbowR: 0.7, lean: -0.1, shiftX: 0, crouch: 0, legSpread: 0.42, legLift: 0, check: "left_up_only" },
  { id: "w17_head_r_hip_l", tier: 1, name: "오른손 머리·왼손 허리", cue: "오른손은 머리! 왼손은 허리!", armL: 46, armR: 148, elbowL: 0.7, elbowR: 0.75, lean: 0.1, shiftX: 0, crouch: 0, legSpread: 0.42, legLift: 0, check: "right_up_only" },
  { id: "w18_belly_hands",  tier: 1, name: "배꼽 앞 두 손 모으기", cue: "배꼽 앞에 두 손 공손히!",  armL: 26,  armR: 26,  elbowL: 0.7, elbowR: 0.7, lean: 0,   shiftX: 0,     crouch: 0.05, legSpread: 0.32, legLift: 0,  check: "hands_center_low" },

  // =========================================================================
  // TIER 2: 보통 (Normal — 20 poses, Waves 4–6, asymmetric & diagonal fun)
  // =========================================================================
  { id: "w19_crab_claws",   tier: 2, name: "꽃게 집게손",       cue: "양팔 꺾어 집게손 쫙!",       armL: 112, armR: 112, elbowL: 0.9, elbowR: 0.9, lean: 0,   shiftX: 0,     crouch: 0.35, legSpread: 0.76, legLift: 0,  check: "crab" },
  { id: "w20_trex_roar",    tier: 2, name: "티라노 어흥",       cue: "팔 접고 반웅크려 어흥!",     armL: 58,  armR: 58,  elbowL: 0.95, elbowR: 0.95, lean: 0.12, shiftX: 0, crouch: 0.55, legSpread: 0.62, legLift: 0,  check: "trex" },
  { id: "w21_robot_lu_rd",  tier: 2, name: "로봇 좌상·우하",    cue: "왼팔 위! 오른팔 아래 삐빅!", armL: 122, armR: 52,  elbowL: 0.9, elbowR: 0.9, lean: 0,   shiftX: 0,     crouch: 0,    legSpread: 0.46, legLift: 0,  check: "robot_lr" },
  { id: "w22_robot_ru_ld",  tier: 2, name: "로봇 우상·좌하",    cue: "오른팔 위! 왼팔 아래 삐빅!", armL: 52,  armR: 122, elbowL: 0.9, elbowR: 0.9, lean: 0,   shiftX: 0,     crouch: 0,    legSpread: 0.46, legLift: 0,  check: "robot_rl" },
  { id: "w23_disco_l",      tier: 2, name: "디스코 왼쪽 대각선", cue: "왼팔 위 대각선 찌르기!",    armL: 145, armR: 38,  elbowL: 0, elbowR: 0.5, lean: -0.22, shiftX: -0.04, crouch: 0.12, legSpread: 0.60, legLift: 0,  check: "disco_l" },
  { id: "w24_disco_r",      tier: 2, name: "디스코 오른쪽 대각선", cue: "오른팔 위 대각선 찌르기!", armL: 38,  armR: 145, elbowL: 0.5, elbowR: 0, lean: 0.22,  shiftX: 0.04,  crouch: 0.12, legSpread: 0.60, legLift: 0,  check: "disco_r" },
  { id: "w25_big_lean_l",   tier: 2, name: "왼쪽으로 크게 기울기", cue: "몸을 왼쪽으로 쭉 기울여요!", armL: 60,  armR: 155, elbowL: 0, elbowR: 0, lean: -0.82, shiftX: -0.08, crouch: 0.05, legSpread: 0.58, legLift: 0,  check: "lean_l" },
  { id: "w26_big_lean_r",   tier: 2, name: "오른쪽으로 크게 기울기", cue: "몸을 오른쪽으로 쭉 기울여요!", armL: 155, armR: 60, elbowL: 0, elbowR: 0, lean: 0.82,  shiftX: 0.08,  crouch: 0.05, legSpread: 0.58, legLift: 0,  check: "lean_r" },
  { id: "w27_starfish_x",   tier: 2, name: "불가사리 X자",      cue: "팔·다리 모두 크게 X자!",     armL: 132, armR: 132, elbowL: 0, elbowR: 0, lean: 0,     shiftX: 0,     crouch: 0,    legSpread: 0.96, legLift: 0,  check: "starfish" },
  { id: "w28_wide_manse",   tier: 2, name: "다리 벌리고 만세",   cue: "다리 넓게 벌리고 만세!",     armL: 162, armR: 162, elbowL: 0, elbowR: 0, lean: 0,     shiftX: 0,     crouch: 0.10, legSpread: 0.92, legLift: 0,  check: "wide_up" },
  { id: "w29_wide_t",       tier: 2, name: "다리 벌리고 T자",   cue: "다리 넓게 벌리고 T자!",      armL: 92,  armR: 92,  elbowL: 0, elbowR: 0, lean: 0,     shiftX: 0,     crouch: 0.14, legSpread: 0.92, legLift: 0,  check: "t_pose" },
  { id: "w30_wide_squat",   tier: 2, name: "다리 벌리고 웅크리기", cue: "스모처럼 넓게 웅크려요!",  armL: 64,  armR: 64,  elbowL: 0.65, elbowR: 0.65, lean: 0, shiftX: 0, crouch: 0.82, legSpread: 0.96, legLift: 0,  check: "squat" },
  { id: "w31_dodge_l",      tier: 2, name: "왼쪽으로 쏙 피하기", cue: "왼쪽 문으로 쏙 이동해요!",   armL: 34,  armR: 34,  elbowL: 0.2, elbowR: 0.2, lean: -0.25, shiftX: -0.24, crouch: 0.10, legSpread: 0.36, legLift: 0, check: "dodge_l" },
  { id: "w32_dodge_r",      tier: 2, name: "오른쪽으로 쏙 피하기", cue: "오른쪽 문으로 쏙 이동해요!", armL: 34,  armR: 34,  elbowL: 0.2, elbowR: 0.2, lean: 0.25,  shiftX: 0.24,  crouch: 0.10, legSpread: 0.36, legLift: 0, check: "dodge_r" },
  { id: "w33_both_arms_l",  tier: 2, name: "양팔 왼쪽으로 나란히", cue: "두 팔을 왼쪽으로 쭉!",     armL: 96,  armR: -22, elbowL: 0, elbowR: 0.3, lean: -0.25, shiftX: -0.06, crouch: 0,    legSpread: 0.45, legLift: 0,  check: "both_left" },
  { id: "w34_both_arms_r",  tier: 2, name: "양팔 오른쪽으로 나란히", cue: "두 팔을 오른쪽으로 쭉!",   armL: -22, armR: 96,  elbowL: 0.3, elbowR: 0, lean: 0.25,  shiftX: 0.06,  crouch: 0,    legSpread: 0.45, legLift: 0,  check: "both_right" },
  { id: "w35_arms_cross",   tier: 2, name: "팔짱 끼기 X자",     cue: "가슴 앞에 멋지게 팔짱!",     armL: -18, armR: -18, elbowL: 0.9, elbowR: 0.9, lean: 0,   shiftX: 0,     crouch: 0,    legSpread: 0.44, legLift: 0,  check: "hands_center_mid" },
  { id: "w36_gorilla",      tier: 2, name: "고릴라 가슴 두드리기", cue: "가슴 두드리며 우호호!",    armL: 58,  armR: 58,  elbowL: 0.9, elbowR: 0.9, lean: 0,   shiftX: 0,     crouch: 0.38, legSpread: 0.78, legLift: 0,  check: "gorilla" },
  { id: "w37_y_lean_l",     tier: 2, name: "Y자 만세 + 왼쪽 기울기", cue: "만세하고 왼쪽으로 기울기!", armL: 136, armR: 158, elbowL: 0, elbowR: 0, lean: -0.58, shiftX: -0.06, crouch: 0,    legSpread: 0.56, legLift: 0,  check: "both_up_lean_l" },
  { id: "w38_y_lean_r",     tier: 2, name: "Y자 만세 + 오른쪽 기울기", cue: "만세하고 오른쪽으로 기울기!", armL: 158, armR: 136, elbowL: 0, elbowR: 0, lean: 0.58, shiftX: 0.06, crouch: 0,    legSpread: 0.56, legLift: 0,  check: "both_up_lean_r" },

  // =========================================================================
  // TIER 3: 익살·도전 (Fun-Wild — 14 poses, Waves 7–8 Golden Fever!)
  // =========================================================================
  { id: "w39_flamingo_l",   tier: 3, name: "플라밍고 왼발 들기", cue: "팔 벌리고 왼발 쏙 들기!",   armL: 92,  armR: 92,  elbowL: 0, elbowR: 0, lean: 0.14,  shiftX: 0,     crouch: 0,    legSpread: 0.42, legLift: -1, check: "flamingo" },
  { id: "w40_flamingo_r",   tier: 3, name: "플라밍고 오른발 들기", cue: "팔 벌리고 오른발 쏙 들기!", armL: 92,  armR: 92,  elbowL: 0, elbowR: 0, lean: -0.14, shiftX: 0,     crouch: 0,    legSpread: 0.42, legLift: 1,  check: "flamingo" },
  { id: "w41_ballerina",    tier: 3, name: "발레리나 아치",      cue: "머리 위 둥근 아치 + 한 발!", armL: 158, armR: 158, elbowL: 0.7, elbowR: 0.7, lean: 0.1, shiftX: 0,  crouch: 0,    legSpread: 0.44, legLift: 1,  check: "heart_above" },
  { id: "w42_taekwondo_l",  tier: 3, name: "태권도 왼쪽 찌르기", cue: "넓게 서서 왼쪽 주먹 쭉!",   armL: 96,  armR: 32,  elbowL: 0, elbowR: 0.85, lean: -0.18, shiftX: -0.04, crouch: 0.36, legSpread: 0.88, legLift: 0, check: "left_side" },
  { id: "w43_taekwondo_r",  tier: 3, name: "태권도 오른쪽 찌르기", cue: "넓게 서서 오른쪽 주먹 쭉!", armL: 32, armR: 96,  elbowL: 0.85, elbowR: 0, lean: 0.18,  shiftX: 0.04,  crouch: 0.36, legSpread: 0.88, legLift: 0, check: "right_side" },
  { id: "w44_ninja_l",      tier: 3, name: "닌자 낮게 왼팔 뻗기", cue: "낮게 숙이고 왼팔 쭉!",      armL: 95,  armR: 25,  elbowL: 0, elbowR: 0.8, lean: -0.28, shiftX: -0.06, crouch: 0.74, legSpread: 0.84, legLift: 0, check: "squat_or_left" },
  { id: "w45_ninja_r",      tier: 3, name: "닌자 낮게 오른팔 뻗기", cue: "낮게 숙이고 오른팔 쭉!",   armL: 25,  armR: 95,  elbowL: 0.8, elbowR: 0, lean: 0.28,  shiftX: 0.06,  crouch: 0.74, legSpread: 0.84, legLift: 0, check: "squat_or_right" },
  { id: "w46_superman",     tier: 3, name: "슈퍼맨 날아가기",    cue: "한 팔 하늘로 슈퍼맨 비행!", armL: 164, armR: 36,  elbowL: 0, elbowR: 0.4, lean: 0.45,  shiftX: 0.04,  crouch: 0.08, legSpread: 0.60, legLift: -1, check: "one_up_lean" },
  { id: "w47_limbo_arch",   tier: 3, name: "림보 아치 스쿼트",   cue: "깊게 앉고 두 팔 머리 위!",  armL: 148, armR: 148, elbowL: 0.3, elbowR: 0.3, lean: 0,   shiftX: 0,     crouch: 0.76, legSpread: 0.78, legLift: 0, check: "squat_or_up" },
  { id: "w48_elephant_l",   tier: 3, name: "코끼리 코 왼쪽 흔들기", cue: "왼쪽으로 코끼리 코 쭉!",  armL: 86,  armR: -15, elbowL: 0.2, elbowR: 0.4, lean: -0.52, shiftX: -0.06, crouch: 0.16, legSpread: 0.56, legLift: 0, check: "both_left" },
  { id: "w49_elephant_r",   tier: 3, name: "코끼리 코 오른쪽 흔들기", cue: "오른쪽으로 코끼리 코 쭉!", armL: -15, armR: 86, elbowL: 0.4, elbowR: 0.2, lean: 0.52,  shiftX: 0.06,  crouch: 0.16, legSpread: 0.56, legLift: 0, check: "both_right" },
  { id: "w50_star_jump",    tier: 3, name: "스타 점프 만세",     cue: "만세하며 별처럼 활짝!",     armL: 146, armR: 146, elbowL: 0, elbowR: 0, lean: 0,     shiftX: 0,     crouch: 0,    legSpread: 1.0,  legLift: 0,  check: "starfish", quietUnsafe: true },
  { id: "w51_coop_heart",   tier: 3, name: "2인 합체 거대 하트 아치", cue: "둘이 손을 맞대고 거대 하트 아치!", armL: 150, armR: 150, elbowL: 0.5, elbowR: 0.5, lean: 0, shiftX: 0, crouch: 0, legSpread: 0.85, legLift: 0, check: "coop_arch", isCoopArch: true },
  { id: "w52_coop_tunnel",  tier: 3, name: "2인 합체 하이파이브 터널", cue: "둘이 가운데서 높게 하이파이브!",  armL: 140, armR: 140, elbowL: 0.2, elbowR: 0.2, lean: 0, shiftX: 0, crouch: 0, legSpread: 0.80, legLift: 0, check: "coop_highfive", isCoopArch: true },
];

export const WALL_POSE_BY_ID = Object.fromEntries(WALL_POSES.map((p) => [p.id, p]));

const WALL_PALETTES = [
  // Pastel sky-blue + sunny yellow base (Mockup 1 signature!)
  { main: 0x7dd3fc, base: 0xfde047, stripe: null, accent: 0x38bdf8, rim: 0xffd43b },
  // Mint-peach foam wall
  { main: 0x6ee7b7, base: 0xfef08a, stripe: null, accent: 0x34d399, rim: 0xffd43b },
  // Lavender-sky foam wall
  { main: 0xc4b5fd, base: 0xf9a8d4, stripe: null, accent: 0xa78bfa, rim: 0xffd43b },
  // Coral-cream foam wall
  { main: 0xfda4af, base: 0xfde68a, stripe: null, accent: 0xfb7185, rim: 0xffd43b },
  // Pastel Rainbow striped wall (Mockup 3 signature!)
  { main: 0x93c5fd, base: 0xfde047, stripe: [0xe8b4f8, 0xfba0b2, 0xfdc57b, 0xfef08a, 0xa7f3d0, 0x93c5fd, 0xc4b5fd], accent: 0xf472b6, rim: 0xffd43b },
  // Golden Fever wall (Waves 7–8)
  { main: 0xfbbf24, base: 0xf97316, stripe: [0xfef08a, 0xfde047, 0xfbbf24, 0xfb923c, 0xfde047], accent: 0xf59e0b, rim: 0xfff3a1 },
];

function shuffleArray(arr) {
  const out = arr.slice();
  for (let i = out.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    const tmp = out[i];
    out[i] = out[j];
    out[j] = tmp;
  }
  return out;
}

/**
 * Builds a non-repeating 8-wall deck tailored for 1P or 2P Benchmark Mixed Mode.
 * - quietMode automatically filters out `quietUnsafe` poses (e.g. w50_star_jump).
 * - 1P: 8 distinct single-cutout walls (Tier 1 x3 -> Tier 2 x3 -> Tier 3 Fever x2).
 * - 2P Mixed Mode:
 *     65% (5 walls: #1, #2, #4, #5, #7) -> Dual Open-Bottom Cutouts (Left Mint P1 + Right Coral P2)
 *     20% (2 walls: #3, #6)             -> Relay One-Shot ("모모 P1 차례!" / "포포 P2 차례!")
 *     15% (1 wall:  #8)                 -> Finale 2P Giant Co-op Arch Wall (w51 or w52)
 */
export function buildWallDeck(is2P, quietMode = true) {
  const filterPool = (tier) =>
    shuffleArray(
      WALL_POSES.filter(
        (p) => p.tier === tier && !p.isCoopArch && (!quietMode || !p.quietUnsafe)
      )
    );

  const t1 = filterPool(1);
  const t2 = filterPool(2);
  const t3 = filterPool(3);
  const coopPool = shuffleArray(WALL_POSES.filter((p) => p.isCoopArch));

  const used = new Set();
  const take = (pool, fallbackPool) => {
    for (const p of pool) {
      if (!used.has(p.id)) {
        used.add(p.id);
        return p;
      }
    }
    for (const p of fallbackPool) {
      if (!used.has(p.id)) {
        used.add(p.id);
        return p;
      }
    }
    return pool[0] || WALL_POSES[0];
  };

  const walls = [];

  if (!is2P) {
    // 1P Mode: 8 unique walls progressing Easy -> Normal -> Golden Fever
    const tiers = [1, 1, 1, 2, 2, 2, 3, 3];
    for (let i = 0; i < 8; i++) {
      const tier = tiers[i];
      const pool = tier === 1 ? t1 : tier === 2 ? t2 : t3;
      const pose = take(pool, t2);
      const isFever = i >= 6;
      const palette = isFever ? WALL_PALETTES[5] : WALL_PALETTES[i % 5];
      walls.push({
        wave: i + 1,
        wallType: "single",
        poseP1: pose,
        poseP2: null,
        relayPlayer: 0,
        isFever,
        palette,
        title: pose.name,
        cue: pose.cue,
      });
    }
    return walls;
  }

  // 2P Benchmark Mixed Mode: 5 Dual (62.5%) + 2 Relay (25%) + 1 Co-op Finale (12.5%)
  const schedule = [
    { type: "dual",  tier: 1, isFever: false },
    { type: "dual",  tier: 1, isFever: false },
    { type: "relay", tier: 1, relayPlayer: 0, isFever: false },
    { type: "dual",  tier: 2, isFever: false },
    { type: "dual",  tier: 2, isFever: false },
    { type: "relay", tier: 2, relayPlayer: 1, isFever: false },
    { type: "dual",  tier: 3, isFever: true },
    { type: "coop",  tier: 3, isFever: true },
  ];

  for (let i = 0; i < schedule.length; i++) {
    const sc = schedule[i];
    const pool = sc.tier === 1 ? t1 : sc.tier === 2 ? t2 : t3;
    if (sc.type === "dual") {
      const p1 = take(pool, t2);
      // Avoid extreme dodge-left/right collisions in dual mode
      const p2 = take(
        pool.filter((p) => !used.has(p.id) && Math.abs(p.shiftX || 0) < 0.15),
        t1
      );
      const palette = sc.isFever ? WALL_PALETTES[5] : i % 2 === 0 ? WALL_PALETTES[4] : WALL_PALETTES[i % 4];
      walls.push({
        wave: i + 1,
        wallType: "dual",
        poseP1: p1,
        poseP2: p2,
        relayPlayer: -1,
        isFever: sc.isFever,
        palette,
        title: `2인 동시 벽!`,
        cue: `P1 ${p1.name} · P2 ${p2.name}`,
      });
    } else if (sc.type === "relay") {
      const pose = take(pool, t2);
      const who = sc.relayPlayer === 0 ? "모모(P1)" : "포포(P2)";
      walls.push({
        wave: i + 1,
        wallType: "relay",
        poseP1: sc.relayPlayer === 0 ? pose : null,
        poseP2: sc.relayPlayer === 1 ? pose : null,
        poseActive: pose,
        relayPlayer: sc.relayPlayer,
        isFever: sc.isFever,
        palette: WALL_PALETTES[i % 4],
        title: `${who} 차례! ${pose.name}`,
        cue: `${who}가 중앙으로! ${pose.cue}`,
      });
    } else {
      const coopPose = coopPool[0] || WALL_POSE_BY_ID.w51_coop_heart;
      walls.push({
        wave: i + 1,
        wallType: "coop",
        poseP1: coopPose,
        poseP2: coopPose,
        relayPlayer: -1,
        isFever: true,
        palette: WALL_PALETTES[5],
        title: `🌈 피날레! ${coopPose.name}`,
        cue: coopPose.cue,
      });
    }
  }

  return walls;
}

/**
 * Generates a smooth, rounded OPEN-BOTTOM FLOOR-CUTOUT silhouette polyline!
 * CRITICAL INVARIANT:
 *   - First point is ALWAYS on the floor: `(leftFootOuterX, wallBottom)`
 *   - Last point is ALWAYS on the floor: `(rightFootOuterX, wallBottom)`
 *   - Every point is strictly inside `(wallLeft + margin, wallRight - margin)` and `y <= wallBottom`.
 *   - Forms a continuous upward-and-over human/pose arch rising from the floor and returning to the floor
 *     so the cutout is 100% OPEN AT THE BOTTOM — NEVER a closed floating window!
 *
 * Returns array of `[x, y]` pairs ordered left-floor -> up left side -> head -> down right side -> right-floor.
 */
export function buildOpenBottomCutoutPoints(pose, wallLeft, wallTop, wallW, wallH, centerNormX = 0.5, scaleMult = 1.0) {
  const wallBottom = wallTop + wallH;
  const shiftPx = (pose.shiftX || 0) * wallW * (scaleMult >= 0.9 ? 1.0 : 0.32);
  const cx = wallLeft + wallW * centerNormX + shiftPx;
  const unit = Math.min(wallW * (scaleMult >= 0.9 ? 0.55 : 0.42), wallH * 0.96) * scaleMult;

  // Special wide 2P Giant Co-op Arch / Heart Tunnel (open all the way to the floor!)
  if (pose.isCoopArch) {
    const archHalfW = clamp(wallW * 0.34, unit * 0.46, wallW * 0.40);
    const archTopY = wallTop + wallH * 0.14;
    const dipY = pose.id === "w51_coop_heart" ? wallTop + wallH * 0.28 : wallTop + wallH * 0.15;
    const pts = [];
    const segs = 28;
    // Left floor -> left side -> left heart lobe -> center dip -> right heart lobe -> right side -> right floor
    pts.push([cx - archHalfW * 0.82, wallBottom]);
    pts.push([cx - archHalfW * 0.90, wallBottom - wallH * 0.24]);
    pts.push([cx - archHalfW * 1.02, wallBottom - wallH * 0.52]);
    for (let i = 0; i <= segs; i++) {
      const u = i / segs;
      if (pose.id === "w51_coop_heart") {
        // Two smooth heart lobes meeting at center dip
        if (u <= 0.5) {
          const a = Math.PI + (u / 0.5) * Math.PI; // PI -> 2PI
          const lx = cx - archHalfW * 0.48 + Math.cos(a) * (archHalfW * 0.52);
          const ly = archTopY + wallH * 0.16 + Math.sin(a) * (wallH * 0.18);
          pts.push([lx, Math.max(wallTop + wallH * 0.09, ly)]);
        } else {
          const a = Math.PI + ((u - 0.5) / 0.5) * Math.PI;
          const rx = cx + archHalfW * 0.48 + Math.cos(a) * (archHalfW * 0.52);
          const ry = archTopY + wallH * 0.16 + Math.sin(a) * (wallH * 0.18);
          pts.push([rx, Math.max(wallTop + wallH * 0.09, ry)]);
        }
      } else {
        // Wide rainbow high-five tunnel arch
        const a = Math.PI + u * Math.PI;
        const ax = cx + Math.cos(a) * archHalfW;
        const ay = dipY + wallH * 0.24 + Math.sin(a) * (wallH * 0.26);
        pts.push([ax, Math.max(wallTop + wallH * 0.09, ay)]);
      }
    }
    pts.push([cx + archHalfW * 1.02, wallBottom - wallH * 0.52]);
    pts.push([cx + archHalfW * 0.90, wallBottom - wallH * 0.24]);
    pts.push([cx + archHalfW * 0.82, wallBottom]);
    return clampCutoutPoints(pts, wallLeft, wallTop, wallW, wallH);
  }

  // Parametric Human Silhouette rising from the floor
  const crouch = clamp(pose.crouch || 0, 0, 1);
  const lean = clamp(pose.lean || 0, -1, 1);
  const spread = clamp(pose.legSpread || 0.42, 0.2, 1.0);
  const legLift = pose.legLift || 0;

  // Vertical landmarks from wallBottom upward
  const figH = unit * (0.86 - crouch * 0.34);
  const hipY = wallBottom - figH * (0.42 - crouch * 0.10);
  const shoulderY = wallBottom - figH * 0.74;
  const headY = wallBottom - figH * 0.90;

  // Horizontal lean shift
  const leanPx = lean * unit * 0.16;
  const hipCx = cx + leanPx * 0.22;
  const shCx = cx + leanPx * 0.85;
  const headCx = cx + leanPx * 1.05;

  // Widths (chubby kid-friendly silhouette with generous margin!)
  const footSpan = unit * (0.14 + spread * 0.22);
  const hipHalfW = unit * (0.12 + crouch * 0.06);
  const shHalfW = unit * 0.14;
  const headR = unit * 0.115;
  const armLen = unit * 0.34;
  const armThick = unit * 0.068;

  // Helper to compute arm tip & elbow in screen Y-Down coords
  const computeArm = (deg, elbowBend, sideSign) => {
    // deg: 0 = straight down, 90 = straight out to sideSign, 180 = straight up
    const rad = ((deg || 0) * Math.PI) / 180;
    const baseX = shCx + sideSign * shHalfW;
    const baseY = shoulderY;
    const dx = Math.sin(rad) * sideSign;
    const dy = Math.cos(rad); // +1 down, -1 up
    const reach = armLen * (1.0 - (elbowBend || 0) * 0.22);
    const tipX = baseX + dx * reach;
    const tipY = baseY + dy * reach;
    // Perpendicular outward normal for rounded sleeve thickness
    const nx = -dy * sideSign;
    const ny = dx * sideSign;
    // Elbow bulge if bent
    const midX = (baseX + tipX) * 0.5 + sideSign * (elbowBend || 0) * unit * 0.08;
    const midY = (baseY + tipY) * 0.5 + (elbowBend || 0) * unit * 0.03;
    return { baseX, baseY, midX, midY, tipX, tipY, nx, ny };
  };

  const armL = computeArm(pose.armL, pose.elbowL, -1);
  const armR = computeArm(pose.armR, pose.elbowR, 1);

  const raw = [];

  // 1) Left Floor Entry -> Left Leg -> Left Hip
  const leftFootX = cx - footSpan - (legLift < 0 ? unit * 0.06 : 0);
  raw.push([leftFootX, wallBottom]);
  if (legLift < 0) {
    // Flamingo left leg tucked out slightly
    raw.push([leftFootX - unit * 0.06, wallBottom - figH * 0.18]);
    raw.push([leftFootX - unit * 0.08, wallBottom - figH * 0.32]);
  } else {
    raw.push([leftFootX * 0.65 + (hipCx - hipHalfW) * 0.35, wallBottom - figH * 0.20]);
  }
  raw.push([hipCx - hipHalfW, hipY]);

  // 2) Left Arm Silhouette (if arm extends outward/upward beyond torso)
  if ((pose.armL || 0) > 22) {
    // Under-arm pit -> elbow -> rounded hand tip -> top of arm -> shoulder
    raw.push([armL.baseX - armThick * 0.25, armL.baseY + armThick * 0.9]);
    raw.push([armL.midX - armL.nx * armThick * 0.75, armL.midY - armL.ny * armThick * 0.75]);
    // Rounded hand cap (3 points)
    const tipDx = (armL.tipX - armL.midX);
    const tipDy = (armL.tipY - armL.midY);
    const tipLen = Math.max(1, Math.hypot(tipDx, tipDy));
    const ux = tipDx / tipLen;
    const uy = tipDy / tipLen;
    raw.push([armL.tipX - armL.nx * armThick * 0.65, armL.tipY - armL.ny * armThick * 0.65]);
    raw.push([armL.tipX + ux * armThick * 0.55, armL.tipY + uy * armThick * 0.55]);
    raw.push([armL.tipX + armL.nx * armThick * 0.65, armL.tipY + armL.ny * armThick * 0.65]);
    raw.push([armL.midX + armL.nx * armThick * 0.75, armL.midY + armL.ny * armThick * 0.75]);
    raw.push([armL.baseX, armL.baseY - armThick * 0.65]);
  } else {
    // Arms tucked close to body (narrow door / belly / cross)
    raw.push([shCx - shHalfW * 1.08, shoulderY + unit * 0.04]);
  }

  // 3) Rounded Head Crown (7 smooth arc points)
  const headArcSteps = 8;
  for (let i = 0; i <= headArcSteps; i++) {
    const a = Math.PI * 1.08 + (i / headArcSteps) * Math.PI * 0.84; // left-neck over top to right-neck
    raw.push([headCx + Math.cos(a) * headR, headY + Math.sin(a) * headR * 1.06]);
  }

  // 4) Right Arm Silhouette
  if ((pose.armR || 0) > 22) {
    raw.push([armR.baseX, armR.baseY - armThick * 0.65]);
    raw.push([armR.midX + armR.nx * armThick * 0.75, armR.midY + armR.ny * armThick * 0.75]);
    const tipDx = (armR.tipX - armR.midX);
    const tipDy = (armR.tipY - armR.midY);
    const tipLen = Math.max(1, Math.hypot(tipDx, tipDy));
    const ux = tipDx / tipLen;
    const uy = tipDy / tipLen;
    raw.push([armR.tipX + armR.nx * armThick * 0.65, armR.tipY + armR.ny * armThick * 0.65]);
    raw.push([armR.tipX + ux * armThick * 0.55, armR.tipY + uy * armThick * 0.55]);
    raw.push([armR.tipX - armR.nx * armThick * 0.65, armR.tipY - armR.ny * armThick * 0.65]);
    raw.push([armR.midX - armR.nx * armThick * 0.75, armR.midY - armR.ny * armThick * 0.75]);
    raw.push([armR.baseX + armThick * 0.25, armR.baseY + armThick * 0.9]);
  } else {
    raw.push([shCx + shHalfW * 1.08, shoulderY + unit * 0.04]);
  }

  // 5) Right Hip -> Right Leg -> Right Floor Exit
  raw.push([hipCx + hipHalfW, hipY]);
  const rightFootX = cx + footSpan + (legLift > 0 ? unit * 0.06 : 0);
  if (legLift > 0) {
    raw.push([rightFootX + unit * 0.08, wallBottom - figH * 0.32]);
    raw.push([rightFootX + unit * 0.06, wallBottom - figH * 0.18]);
  } else {
    raw.push([rightFootX * 0.65 + (hipCx + hipHalfW) * 0.35, wallBottom - figH * 0.20]);
  }
  raw.push([rightFootX, wallBottom]);

  // Apply 2 passes of Chaikin corner-cutting smoothing (keeping first & last floor endpoints pinned!)
  const smoothed = chaikinSmoothOpen(raw, 2);
  return clampCutoutPoints(smoothed, wallLeft, wallTop, wallW, wallH);
}

function chaikinSmoothOpen(pts, iterations = 2) {
  let cur = pts;
  for (let it = 0; it < iterations; it++) {
    if (cur.length < 3) break;
    const next = [cur[0]];
    for (let i = 0; i < cur.length - 1; i++) {
      const p0 = cur[i];
      const p1 = cur[i + 1];
      if (i > 0) {
        next.push([p0[0] * 0.75 + p1[0] * 0.25, p0[1] * 0.75 + p1[1] * 0.25]);
      }
      if (i < cur.length - 2) {
        next.push([p0[0] * 0.25 + p1[0] * 0.75, p0[1] * 0.25 + p1[1] * 0.75]);
      }
    }
    next.push(cur[cur.length - 1]);
    cur = next;
  }
  return cur;
}

function clampCutoutPoints(pts, wallLeft, wallTop, wallW, wallH) {
  const padX = Math.max(8, wallW * 0.045);
  const padTop = Math.max(10, wallH * 0.065);
  const minX = wallLeft + padX;
  const maxX = wallLeft + wallW - padX;
  const minY = wallTop + padTop;
  const maxY = wallTop + wallH;
  return pts.map(([x, y], idx) => {
    const cx = clamp(x, minX, maxX);
    // Guarantee exact floor anchoring at both open-bottom endpoints!
    if (idx === 0 || idx === pts.length - 1) return [cx, maxY];
    return [cx, clamp(y, minY, maxY - 2)];
  });
}

/**
 * Builds the SINGLE concave outer polygon for the entire foam wall with 1 OR 2 open-bottom floor cutouts!
 * Winding:
 *   Top-Left (rounded) -> Top-Right (rounded) -> Bottom-Right (rounded) ->
 *   [Rightmost cutout: rightFloor -> silhouette reversed -> leftFloor] ->
 *   [Leftmost cutout (if dual): rightFloor -> silhouette reversed -> leftFloor] ->
 *   Bottom-Left (rounded) -> close!
 *
 * Returns flat `[x0, y0, x1, y1, ...]` array ready for PixiJS `gfx.poly(flat).fill(...)`!
 */
export function buildFoamWallPolygon(wallLeft, wallTop, wallW, wallH, cutouts, cornerR = 26) {
  const wallRight = wallLeft + wallW;
  const wallBottom = wallTop + wallH;
  const r = Math.min(cornerR, wallW * 0.12, wallH * 0.14);
  const poly = [];

  const pushArc = (cx, cy, rad, startA, endA, steps = 5) => {
    for (let i = 0; i <= steps; i++) {
      const a = startA + ((endA - startA) * i) / steps;
      poly.push(cx + Math.cos(a) * rad, cy + Math.sin(a) * rad);
    }
  };

  // Top-left corner -> Top-right corner -> Bottom-right corner
  pushArc(wallLeft + r, wallTop + r, r, Math.PI, Math.PI * 1.5, 5);
  pushArc(wallRight - r, wallTop + r, r, Math.PI * 1.5, Math.PI * 2.0, 5);
  pushArc(wallRight - r, wallBottom - r, r, 0, Math.PI * 0.5, 4);

  // Walk along the bottom edge from RIGHT to LEFT, carving each open-bottom cutout!
  // Sort cutouts right-to-left by their floor center X
  const sortedCutouts = cutouts
    .slice()
    .sort((a, b) => b[b.length - 1][0] - a[a.length - 1][0]);

  for (const cPts of sortedCutouts) {
    // Traverse cutout from right floor -> up over silhouette -> down to left floor
    for (let i = cPts.length - 1; i >= 0; i--) {
      poly.push(cPts[i][0], cPts[i][1]);
    }
  }

  // Bottom-left corner
  pushArc(wallLeft + r, wallBottom - r, r, Math.PI * 0.5, Math.PI, 4);

  return poly;
}

function hexToCss(hex) {
  return "#" + (hex >>> 0).toString(16).padStart(6, "0");
}

function drawCanvasStar3D(ctx, cx, cy, rOuter, rInner) {
  ctx.save();
  ctx.beginPath();
  for (let i = 0; i < 10; i++) {
    const r = i % 2 === 0 ? rOuter : rInner;
    const a = -Math.PI / 2 + (i * Math.PI) / 5;
    const px = cx + Math.cos(a) * r;
    const py = cy + Math.sin(a) * r;
    if (i === 0) ctx.moveTo(px, py);
    else ctx.lineTo(px, py);
  }
  ctx.closePath();
  ctx.fillStyle = "#FFD43B";
  ctx.fill();
  ctx.lineWidth = Math.max(3, rOuter * 0.2);
  ctx.strokeStyle = "#1E3A5F";
  ctx.lineJoin = "round";
  ctx.stroke();
  ctx.beginPath();
  for (let i = 0; i < 10; i++) {
    const r = (i % 2 === 0 ? rOuter : rInner) * 0.52;
    const a = -Math.PI / 2 + (i * Math.PI) / 5;
    const px = cx - rOuter * 0.06 + Math.cos(a) * r;
    const py = cy - rOuter * 0.08 + Math.sin(a) * r;
    if (i === 0) ctx.moveTo(px, py);
    else ctx.lineTo(px, py);
  }
  ctx.closePath();
  ctx.fillStyle = "rgba(255, 246, 175, 0.8)";
  ctx.fill();
  ctx.restore();
}

/**
 * Paints a single-connected, ZERO-self-intersection parametric human/pose silhouette
 * using thick rounded capsules + an open-bottom floor trapezoid extending past `wallBottom`.
 * Used for both the 3-pass glowing rim (`expand > 0`) and the `destination-out` punch-out (`expand = 0`).
 * Returns `{ cx, topY }` for floating P1/P2 speech-bubble placement.
 */
function paintParametricSilhouette(ctx, pose, wallLeft, wallTop, wallW, wallH, centerNormX, scaleMult, expand) {
  const wallBottom = wallTop + wallH;
  const shiftPx = (pose.shiftX || 0) * wallW * (scaleMult >= 0.9 ? 0.9 : 0.28);
  const cx = clamp(wallLeft + wallW * centerNormX + shiftPx, wallLeft + wallW * 0.16, wallLeft + wallW * 0.84);
  const unit = Math.min(wallW * (scaleMult >= 0.9 ? 0.62 : 0.44), wallH * 0.96) * scaleMult;

  ctx.lineCap = "round";
  ctx.lineJoin = "round";

  // 2P Giant Co-op Heart / Arch Tunnel (100% open to the floor!)
  if (pose.isCoopArch) {
    const archHalfW = clamp(wallW * 0.31, unit * 0.44, wallW * 0.37) + expand;
    const archTopY = wallTop + wallH * 0.17 - expand;
    ctx.beginPath();
    ctx.moveTo(cx - archHalfW * 0.86, wallBottom + 28);
    ctx.lineTo(cx - archHalfW * 0.98, wallBottom - wallH * 0.46);
    if (pose.id === "w51_coop_heart") {
      // Twin puffy heart lobes opening cleanly to the floor
      ctx.bezierCurveTo(
        cx - archHalfW * 1.02, archTopY - wallH * 0.04,
        cx - archHalfW * 0.16, archTopY - wallH * 0.04,
        cx, archTopY + wallH * 0.14
      );
      ctx.bezierCurveTo(
        cx + archHalfW * 0.16, archTopY - wallH * 0.04,
        cx + archHalfW * 1.02, archTopY - wallH * 0.04,
        cx + archHalfW * 0.98, wallBottom - wallH * 0.46
      );
    } else {
      // Wide rounded high-five rainbow arch tunnel
      ctx.bezierCurveTo(
        cx - archHalfW * 0.98, archTopY,
        cx + archHalfW * 0.98, archTopY,
        cx + archHalfW * 0.98, wallBottom - wallH * 0.46
      );
    }
    ctx.lineTo(cx + archHalfW * 0.86, wallBottom + 28);
    ctx.closePath();
    ctx.fill();
    return { cx, topY: wallTop + wallH * 0.15 };
  }

  const crouch = clamp(pose.crouch || 0, 0, 1);
  const lean = clamp(pose.lean || 0, -1, 1);
  const spread = clamp(pose.legSpread || 0.42, 0.22, 1.0);
  const legLift = pose.legLift || 0;

  // Vertical landmarks measured upward from floor (wallBottom)
  const figH = unit * (0.86 - crouch * 0.34);
  const hipY = wallBottom - figH * (0.40 - crouch * 0.08);
  const shoulderY = wallBottom - figH * 0.72;
  const headY = Math.max(wallTop + unit * 0.14, wallBottom - figH * 0.89);

  // Horizontal lean offsets
  const leanPx = lean * unit * 0.16;
  const hipCx = cx + leanPx * 0.22;
  const shCx = cx + leanPx * 0.85;
  const headCx = cx + leanPx * 1.05;

  // Generous kid-friendly silhouette proportions
  const footSpan = unit * (0.14 + spread * 0.20);
  const hipHalfW = unit * (0.115 + crouch * 0.055);
  const torsoW = unit * (0.24 + crouch * 0.08);
  const headR = unit * 0.118;
  const armW = unit * 0.112;
  const armLen = unit * 0.35;
  const shHalfW = unit * 0.125;

  // 1) Open-Bottom Floor Arch / Legs (solid filled polygon from floor up to hips — ALWAYS open to floor!)
  const leftFootX = cx - footSpan - expand;
  const rightFootX = cx + footSpan + expand;
  ctx.beginPath();
  ctx.moveTo(leftFootX, wallBottom + 28);
  ctx.lineTo(hipCx - hipHalfW - expand, hipY);
  ctx.lineTo(hipCx + hipHalfW + expand, hipY);
  ctx.lineTo(rightFootX, wallBottom + 28);
  ctx.closePath();
  ctx.fill();

  // Optional flamingo raised leg capsule
  if (legLift !== 0) {
    const side = legLift < 0 ? -1 : 1;
    const kneeX = hipCx + side * unit * 0.22;
    const kneeY = hipY + unit * 0.06;
    const footX = hipCx + side * unit * 0.14;
    const footY = hipY + unit * 0.22;
    ctx.lineWidth = unit * 0.11 + expand * 2;
    ctx.beginPath();
    ctx.moveTo(hipCx + side * hipHalfW * 0.5, hipY);
    ctx.lineTo(kneeX, kneeY);
    ctx.lineTo(footX, footY);
    ctx.stroke();
  }

  // 2) Rounded Torso Capsule (hips -> shoulders)
  ctx.lineWidth = torsoW + expand * 2;
  ctx.beginPath();
  ctx.moveTo(hipCx, hipY + unit * 0.03);
  ctx.lineTo(shCx, shoulderY);
  ctx.stroke();

  // 3) Rounded Head Circle + Neck connector
  ctx.lineWidth = unit * 0.13 + expand * 2;
  ctx.beginPath();
  ctx.moveTo(shCx, shoulderY);
  ctx.lineTo(headCx, headY);
  ctx.stroke();

  ctx.beginPath();
  ctx.arc(headCx, headY, headR + expand, 0, Math.PI * 2);
  ctx.fill();

  // 4) Left & Right Arm Capsules (2-segment rounded capsules — NEVER self-intersect!)
  const paintArm = (deg, elbowBend, sideSign) => {
    const rad = ((deg || 0) * Math.PI) / 180;
    const sx = shCx + sideSign * shHalfW;
    const sy = shoulderY + unit * 0.02;
    const dx = Math.sin(rad) * sideSign;
    const dy = Math.cos(rad); // +1 down, -1 up
    const reach = armLen * (1.0 - (elbowBend || 0) * 0.18);
    const tipX = clamp(sx + dx * reach, wallLeft + 34, wallLeft + wallW - 34);
    const tipY = clamp(sy + dy * reach, wallTop + 34, wallBottom - 24);
    const midX = (sx + tipX) * 0.5 + sideSign * (elbowBend || 0) * unit * 0.09;
    const midY = (sy + tipY) * 0.5 + (elbowBend || 0) * unit * 0.03;

    ctx.lineWidth = armW + expand * 2;
    ctx.beginPath();
    ctx.moveTo(sx, sy);
    ctx.lineTo(midX, midY);
    ctx.lineTo(tipX, tipY);
    ctx.stroke();
  };

  paintArm(pose.armL, pose.elbowL, -1);
  paintArm(pose.armR, pose.elbowR, 1);

  return { cx: headCx, topY: Math.max(wallTop + 26, headY - headR) };
}

/**
 * Pre-bakes a 3D Puffy Open-Bottom Foam Wall onto an offscreen HTMLCanvasElement (called ONCE per wave/fit change!).
 * - Zero self-intersections across all 52 poses (capsule union + destination-out punch-out).
 * - Full-width pastel rainbow foam cushions for 2P Dual / Rainbow walls (Mockup 3).
 * - Pastel sky-blue + full-width sunny yellow base for 1P walls (Mockup 1).
 * - Returns `{ canvas, wallRect: { x, y, w, h }, cutoutTops }`.
 */
export function bakeOpenBottomWallCanvas(wallSpec, fitP1 = false, fitP2 = false) {
  const isDual = wallSpec.wallType === "dual";
  const isCoop = wallSpec.wallType === "coop";
  const isFever = Boolean(wallSpec.isFever);
  const pal = wallSpec.palette || { main: 0x7dd3fc, base: 0xfde047, stripe: null };

  const cw = isDual ? 1280 : 960;
  const ch = isDual ? 540 : 580;
  const pad = 26;
  const wx = pad;
  const wy = pad;
  const wallW = cw - pad * 2;
  const wallH = ch - pad * 2;
  const wallBottom = wy + wallH;
  const cornerR = isDual ? 34 : 44;

  const canvas = document.createElement("canvas");
  canvas.width = cw;
  canvas.height = ch;
  const ctx = canvas.getContext("2d");

  // 1) Draw 3D Puffy Foam Wall Body (clipped cleanly to rounded rectangle)
  ctx.save();
  ctx.beginPath();
  ctx.roundRect(wx, wy, wallW, wallH, cornerR);
  ctx.clip();

  if (isDual || (pal.stripe && pal.stripe.length > 0)) {
    // Full-width horizontal pastel rainbow foam cushions (Mockup 3 parity!)
    const stripes = isFever
      ? ["#FEF08A", "#FDE047", "#FBBF24", "#FB923C", "#FDE047", "#FEF08A"]
      : ["#E8B4F8", "#FBA0B2", "#FDC57B", "#FEF08A", "#A7F3D0", "#93C5FD", "#C4B5FD"];
    const bandH = wallH / stripes.length;
    for (let i = 0; i < stripes.length; i++) {
      const by = wy + i * bandH;
      const g = ctx.createLinearGradient(0, by, 0, by + bandH);
      g.addColorStop(0, "#FFFFFF");
      g.addColorStop(0.18, stripes[i]);
      g.addColorStop(0.84, stripes[i]);
      g.addColorStop(1, "rgba(15, 23, 42, 0.14)");
      ctx.fillStyle = stripes[i];
      ctx.fillRect(wx, by, wallW, bandH + 1);
      // Soft pillow highlight at top of each foam tube
      const hi = ctx.createLinearGradient(0, by, 0, by + bandH);
      hi.addColorStop(0, "rgba(255,255,255,0.42)");
      hi.addColorStop(0.35, "rgba(255,255,255,0.0)");
      hi.addColorStop(0.82, "rgba(15,23,42,0.0)");
      hi.addColorStop(1, "rgba(15,23,42,0.16)");
      ctx.fillStyle = hi;
      ctx.fillRect(wx, by, wallW, bandH + 1);
    }
  } else {
    // Mockup 1 signature: Puffy Pastel Sky-Blue top + Sunny Yellow lower foam base!
    const topH = wallH * 0.66;
    const topGrad = ctx.createLinearGradient(0, wy, 0, wy + topH);
    topGrad.addColorStop(0, "#A5E4FF");
    topGrad.addColorStop(0.55, hexToCss(pal.main));
    topGrad.addColorStop(1, "#5BC0F8");
    ctx.fillStyle = topGrad;
    ctx.fillRect(wx, wy, wallW, topH + 2);

    // Subtle horizontal cushion seam shadow
    ctx.fillStyle = "rgba(15, 23, 42, 0.12)";
    ctx.fillRect(wx, wy + topH - 3, wallW, 6);

    const botGrad = ctx.createLinearGradient(0, wy + topH, 0, wallBottom);
    botGrad.addColorStop(0, "#FEF08A");
    botGrad.addColorStop(0.4, hexToCss(pal.base));
    botGrad.addColorStop(1, "#FACC15");
    ctx.fillStyle = botGrad;
    ctx.fillRect(wx, wy + topH, wallW, wallH - topH + 2);
  }

  // Soft 3D top specular highlight & inner bevel shadow
  const sheen = ctx.createLinearGradient(0, wy, 0, wy + wallH * 0.16);
  sheen.addColorStop(0, "rgba(255,255,255,0.48)");
  sheen.addColorStop(1, "rgba(255,255,255,0)");
  ctx.fillStyle = sheen;
  ctx.fillRect(wx, wy, wallW, wallH * 0.16);

  const sideShade = ctx.createLinearGradient(wx, 0, wx + wallW, 0);
  sideShade.addColorStop(0, "rgba(15,23,42,0.12)");
  sideShade.addColorStop(0.06, "rgba(15,23,42,0)");
  sideShade.addColorStop(0.94, "rgba(15,23,42,0)");
  sideShade.addColorStop(1, "rgba(15,23,42,0.16)");
  ctx.fillStyle = sideShade;
  ctx.fillRect(wx, wy, wallW, wallH);

  // Cute 3D Gold Stars pinned on outer foam cheeks (Mockup 2 polish!)
  const starSpots = isDual
    ? [
        [wx + wallW * 0.06, wy + wallH * 0.22, 22],
        [wx + wallW * 0.94, wy + wallH * 0.24, 22],
        [wx + wallW * 0.50, wy + wallH * 0.20, 20],
        [wx + wallW * 0.50, wy + wallH * 0.62, 18],
      ]
    : [
        [wx + wallW * 0.11, wy + wallH * 0.24, 26],
        [wx + wallW * 0.89, wy + wallH * 0.22, 26],
        [wx + wallW * 0.13, wy + wallH * 0.54, 20],
        [wx + wallW * 0.87, wy + wallH * 0.56, 22],
      ];
  starSpots.forEach(([sx, sy, sr]) => drawCanvasStar3D(ctx, sx, sy, sr, sr * 0.46));

  // Build cutout list
  const cutouts = [];
  if (isDual) {
    cutouts.push(
      {
        pose: wallSpec.poseP1,
        centerNormX: 0.27,
        scaleMult: 0.88,
        glow: fitP1 ? "#22FF88" : "#38EF7D",
        main: fitP1 ? "#22FF88" : "#5CEFE2",
        label: "P1",
        matched: fitP1,
      },
      {
        pose: wallSpec.poseP2,
        centerNormX: 0.73,
        scaleMult: 0.88,
        glow: fitP2 ? "#22FF88" : "#FF6B81",
        main: fitP2 ? "#22FF88" : "#FF7D89",
        label: "P2",
        matched: fitP2,
      }
    );
  } else {
    const activePose = wallSpec.poseActive || wallSpec.poseP1 || wallSpec.poseP2;
    const anyFit = wallSpec.wallType === "relay" ? (wallSpec.relayPlayer === 0 ? fitP1 : fitP2) : fitP1;
    cutouts.push({
      pose: activePose,
      centerNormX: 0.50,
      scaleMult: isCoop ? 1.04 : 0.98,
      glow: anyFit ? "#22FF88" : "#FFB703",
      main: anyFit ? "#22FF88" : "#FFD43B",
      label: null,
      matched: anyFit,
    });
  }

  // 2) 3-Pass Glowing Open-Bottom Rim (outer glow -> solid rim -> crisp white inner rim)
  const cutoutTops = [];
  for (const c of cutouts) {
    // Pass 1: Soft luminous halo
    ctx.save();
    ctx.fillStyle = c.glow;
    ctx.strokeStyle = c.glow;
    ctx.shadowColor = c.glow;
    ctx.shadowBlur = c.matched ? 28 : 18;
    paintParametricSilhouette(ctx, c.pose, wx, wy, wallW, wallH, c.centerNormX, c.scaleMult, c.matched ? 20 : 15);
    ctx.restore();

    // Pass 2: Bold main glowing rim
    ctx.save();
    ctx.fillStyle = c.main;
    ctx.strokeStyle = c.main;
    paintParametricSilhouette(ctx, c.pose, wx, wy, wallW, wallH, c.centerNormX, c.scaleMult, c.matched ? 12 : 9);
    ctx.restore();

    // Pass 3: Bright white inner tube highlight
    ctx.save();
    ctx.fillStyle = "#FFFFFF";
    ctx.strokeStyle = "#FFFFFF";
    paintParametricSilhouette(ctx, c.pose, wx, wy, wallW, wallH, c.centerNormX, c.scaleMult, 4);
    ctx.restore();
  }

  // 3) Punch out EXACT union silhouette cleanly all the way to the floor (ZERO self-intersections!)
  ctx.save();
  ctx.globalCompositeOperation = "destination-out";
  ctx.fillStyle = "#000000";
  ctx.strokeStyle = "#000000";
  for (const c of cutouts) {
    const topInfo = paintParametricSilhouette(ctx, c.pose, wx, wy, wallW, wallH, c.centerNormX, c.scaleMult, 0);
    cutoutTops.push({
      normX: (topInfo.cx - wx) / wallW,
      normY: (topInfo.topY - wy) / wallH,
      label: c.label,
      matched: c.matched,
      badgeCol: c.label === "P1" ? 0x38d9c8 : 0xff7d89,
    });
  }
  ctx.restore();

  // Crisp outer foam wall border (drawn inside clip so punched-out floor stays 100% open!)
  ctx.restore(); // end roundRect clip

  return { canvas, wallRect: { x: wx, y: wy, w: wallW, h: wallH }, cutoutTops };
}

/**
 * Live 14-Joint Pose Evaluator for ALL 52 Wall Poses!
 * Kid-friendly tolerance so 4–6 year olds get responsive, joyful feedback.
 * Returns { matched: boolean, score: 0..1 }.
 */
export function evaluateWallPose(player, pose) {
  if (!player || !pose) return { matched: false, score: 0 };
  const m = player.metrics;

  // Dev / Pointer-mouse test fallback (when no MediaPipe metrics)
  if (!m) {
    const hy = Math.min(player.leftHand.y, player.rightHand.y);
    const hx = player.centerX ?? 0.5;
    if (pose.check === "squat" || pose.check === "trex" || pose.check === "squat_or_left" || pose.check === "squat_or_right") {
      return { matched: hy > 0.58, score: hy > 0.58 ? 1 : 0.35 };
    }
    if (pose.check === "dodge_l") return { matched: hx < 0.42, score: hx < 0.42 ? 1 : 0.4 };
    if (pose.check === "dodge_r") return { matched: hx > 0.58, score: hx > 0.58 ? 1 : 0.4 };
    return { matched: hy < 0.54, score: hy < 0.54 ? 1 : 0.4 };
  }

  const headY = player.head.y;
  const shY = m.shoulderY;
  const hipY = m.hipY;
  const th = Math.max(0.08, m.torsoH);
  const sw = Math.max(0.06, m.shoulderW);
  const lH = player.leftHand;
  const rH = player.rightHand;
  const cx = player.centerX ?? 0.5;

  const lUp = lH.y < headY + th * 0.14;
  const rUp = rH.y < headY + th * 0.14;
  const bothUp = lUp && rUp;
  const lAboveSh = lH.y < shY - th * 0.02;
  const rAboveSh = rH.y < shY - th * 0.02;
  const bothAboveSh = lAboveSh && rAboveSh;
  const lSide = Math.abs(lH.y - shY) < th * 0.58 && (cx - lH.x) > sw * 0.72;
  const rSide = Math.abs(rH.y - shY) < th * 0.58 && (rH.x - cx) > sw * 0.72;
  const squatting = Boolean(m.isSquatting) || headY > 0.52 || (lH.y > hipY - th * 0.08 && rH.y > hipY - th * 0.08 && headY > 0.48);

  // Signed torso lean (head relative to hip center): < 0 lean left, > 0 lean right
  const hipMidX = player.hips?.[0] && player.hips?.[1] ? (player.hips[0].x + player.hips[1].x) * 0.5 : cx;
  const signedLean = (player.head.x - hipMidX) / Math.max(0.08, th);

  let ok = false;
  switch (pose.check) {
    case "both_up":
    case "v_up":
      ok = bothUp || (bothAboveSh && Math.max(m.lElbowAngle, m.rElbowAngle) > 100);
      break;
    case "t_pose":
      ok = m.wristSpan > sw * 1.65 && Math.abs(lH.y - shY) < th * 0.58 && Math.abs(rH.y - shY) < th * 0.58;
      break;
    case "lean_l_arms":
      ok = (signedLean < -0.10 || lH.y > rH.y + th * 0.22) && m.wristSpan > sw * 1.35;
      break;
    case "lean_r_arms":
      ok = (signedLean > 0.10 || rH.y > lH.y + th * 0.22) && m.wristSpan > sw * 1.35;
      break;
    case "squat":
      ok = squatting;
      break;
    case "left_up_only":
      ok = lUp && !rUp;
      break;
    case "right_up_only":
      ok = rUp && !lUp;
      break;
    case "left_side":
      ok = lSide || ((cx - lH.x) > sw * 0.85 && Math.abs(lH.y - shY) < th * 0.65);
      break;
    case "right_side":
      ok = rSide || ((rH.x - cx) > sw * 0.85 && Math.abs(rH.y - shY) < th * 0.65);
      break;
    case "penguin_a":
      ok = lH.y > shY + th * 0.15 && rH.y > shY + th * 0.15 && m.wristSpan > sw * 1.05 && m.wristSpan < sw * 2.15;
      break;
    case "narrow_stand":
      ok = lH.y > shY + th * 0.18 && rH.y > shY + th * 0.18 && m.wristSpan < sw * 1.45;
      break;
    case "heart_above":
      ok = bothUp && m.wristSpan < sw * 1.05;
      break;
    case "rabbit_ears":
      ok = bothUp && m.lElbowAngle < 135 && m.rElbowAngle < 135 && m.wristSpan < sw * 1.35;
      break;
    case "hands_center_low":
      ok = lH.y > shY + th * 0.12 && rH.y > shY + th * 0.12 && m.wristSpan < sw * 1.05;
      break;
    case "hands_center_mid":
      ok = Math.abs(lH.y - (shY + th * 0.35)) < th * 0.45 && Math.abs(rH.y - (shY + th * 0.35)) < th * 0.45 && m.wristSpan < sw * 1.05;
      break;
    case "crab":
      ok = bothAboveSh && m.lElbowAngle < 140 && m.rElbowAngle < 140 && m.wristSpan > sw * 1.1;
      break;
    case "trex":
      ok = m.lElbowAngle < 125 && m.rElbowAngle < 125 && lH.y > shY - th * 0.15 && rH.y > shY - th * 0.15 && (squatting || headY > 0.46);
      break;
    case "robot_lr":
      ok = lH.y < shY + th * 0.08 && rH.y > shY + th * 0.15 && (rH.y - lH.y) > th * 0.38;
      break;
    case "robot_rl":
      ok = rH.y < shY + th * 0.08 && lH.y > shY + th * 0.15 && (lH.y - rH.y) > th * 0.38;
      break;
    case "disco_l":
      ok = lUp && rH.y > shY;
      break;
    case "disco_r":
      ok = rUp && lH.y > shY;
      break;
    case "lean_l":
      ok = signedLean < -0.14 || m.torsoLean > 0.16;
      break;
    case "lean_r":
      ok = signedLean > 0.14 || m.torsoLean > 0.16;
      break;
    case "starfish":
    case "wide_up":
      ok = (bothAboveSh || m.wristSpan > sw * 1.65) && (m.ankleSpan > sw * 1.05 || bothUp);
      break;
    case "dodge_l":
      ok = cx < 0.42;
      break;
    case "dodge_r":
      ok = cx > 0.58;
      break;
    case "both_left":
      ok = lH.x < cx - sw * 0.12 && rH.x < cx + sw * 0.35;
      break;
    case "both_right":
      ok = rH.x > cx + sw * 0.12 && lH.x > cx - sw * 0.35;
      break;
    case "gorilla":
      ok = m.lElbowAngle < 130 && m.rElbowAngle < 130 && m.wristSpan < sw * 1.25;
      break;
    case "both_up_lean_l":
      ok = bothAboveSh && (signedLean < -0.09 || lH.y > rH.y + th * 0.06);
      break;
    case "both_up_lean_r":
      ok = bothAboveSh && (signedLean > 0.09 || rH.y > lH.y + th * 0.06);
      break;
    case "flamingo":
      ok = m.footLift > th * 0.18 || (!m.lowerVisible && m.wristSpan > sw * 1.55);
      break;
    case "squat_or_left":
      ok = squatting || lSide;
      break;
    case "squat_or_right":
      ok = squatting || rSide;
      break;
    case "one_up_lean":
      ok = (lUp || rUp) && (m.torsoLean > 0.10 || Math.abs(lH.y - rH.y) > th * 0.35);
      break;
    case "squat_or_up":
      ok = (squatting && (lAboveSh || rAboveSh)) || (bothUp && headY > 0.46);
      break;
    default:
      ok = bothUp;
      break;
  }

  return { matched: ok, score: ok ? 1.0 : 0.25 };
}

/**
 * 2P Giant Co-op Arch Wall evaluator (Finale Wave 8).
 */
export function evaluateWallCoop(players, pose) {
  if (!players || players.length < 2) {
    // Graceful 1-person fallback if second player stepped out
    const p0 = players?.[0];
    if (!p0) return { matched: false, score: 0 };
    const up = p0.handsUp || p0.leftHand.y < (p0.head?.y ?? 0.4) + 0.12;
    return { matched: up, score: up ? 1 : 0.3 };
  }
  const sorted = players.slice().sort((a, b) => (a.centerX ?? 0.5) - (b.centerX ?? 0.5));
  const p1 = sorted[0];
  const p2 = sorted[1];
  const p1Top = p1.leftHand.y < p1.rightHand.y ? p1.leftHand : p1.rightHand;
  const p2Top = p2.rightHand.y < p2.leftHand.y ? p2.rightHand : p2.leftHand;
  const dist = Math.hypot(p1Top.x - p2Top.x, p1Top.y - p2Top.y);
  const p1Up = p1Top.y < (p1.head?.y ?? 0.42) + 0.14;
  const p2Up = p2Top.y < (p2.head?.y ?? 0.42) + 0.14;
  const matched = (p1Up && p2Up && dist < 0.34) || (p1.handsUp && p2.handsUp);
  return { matched, score: matched ? 1.0 : clamp(1 - dist, 0.2, 0.85) };
}

/**
 * Live DancePuppetRig 6-Part Pose Adapter!
 * Maps ANY of the 52 Wall PoseSpecs directly into canonical Y-Up / CCW+ joint angles
 * and writes them into `rig` with smooth exponential cross-fade + lively breathing/celebration!
 *
 * Canonical angle reminder (Y-Up / CCW+, negated by DancePuppetRig for PixiJS CW+):
 *   armL: 0 = down, -1.57 = horizontal left, -2.25 = high V/up, +0.45 = across chest
 *   armR: 0 = down, +1.57 = horizontal right, +2.25 = high V/up, -0.45 = across chest
 *   body: > 0 leans left, < 0 leans right
 *   legL < 0 / legR > 0 spreads outward
 */
export function applyWallPoseToRig(rig, pose, dt, timeSec, mood = "hint") {
  if (!rig || !pose) return;
  const safeDt = clamp(dt || 0.016, 0, 0.1);
  const breathe = Math.sin(timeSec * 3.8);

  let tgtBody = -(pose.lean || 0) * 0.42;
  let tgtHead = (pose.lean || 0) * 0.22 + 0.05 * breathe;
  let tgtArmL = -((pose.armL || 0) * Math.PI) / 180 * 0.76;
  let tgtArmR = ((pose.armR || 0) * Math.PI) / 180 * 0.76;
  let tgtLegL = -(0.12 + (pose.legSpread || 0.42) * 0.42);
  let tgtLegR = 0.12 + (pose.legSpread || 0.42) * 0.42;
  let tgtHopY = -(pose.crouch || 0) * 0.14 + 0.015 * Math.abs(breathe);
  let tgtSquash = -(pose.crouch || 0) * 0.95 + 0.08 * breathe;
  let tgtHeadBob = 0.014 * breathe;

  if (pose.legLift < 0) {
    tgtLegL = -0.82;
    tgtHopY += 0.03;
  } else if (pose.legLift > 0) {
    tgtLegR = 0.82;
    tgtHopY += 0.03;
  }

  // Expressive moods: "fit" (happy sparkle), "pass" (big cheer jump!), "bounce" (comical giggle wobble!)
  if (mood === "pass") {
    const cheer = Math.abs(Math.sin(timeSec * 12));
    tgtArmL = -2.25 + 0.16 * Math.sin(timeSec * 14);
    tgtArmR = 2.25 - 0.16 * Math.sin(timeSec * 14);
    tgtHopY = 0.14 * cheer;
    tgtSquash = 0.45 * cheer;
    tgtBody = 0.10 * Math.sin(timeSec * 10);
  } else if (mood === "bounce") {
    const gigg = Math.sin(timeSec * 18);
    tgtBody = 0.24 * gigg;
    tgtHead = -0.28 * gigg;
    tgtArmL = -0.85 + 0.35 * gigg;
    tgtArmR = 0.85 + 0.35 * gigg;
    tgtHopY = -0.05 + 0.04 * Math.abs(gigg);
    tgtSquash = -0.35 * Math.abs(gigg);
  } else if (mood === "fit") {
    tgtHopY += 0.035 * Math.abs(Math.sin(timeSec * 8));
    tgtHead += 0.08 * Math.sin(timeSec * 8);
  }

  const alpha = Math.min(1, safeDt * 11.0);
  const cur = rig.currentPose;
  cur.body += alpha * (tgtBody - cur.body);
  cur.head += alpha * (tgtHead - cur.head);
  cur.armL += alpha * (tgtArmL - cur.armL);
  cur.armR += alpha * (tgtArmR - cur.armR);
  cur.legL += alpha * (tgtLegL - cur.legL);
  cur.legR += alpha * (tgtLegR - cur.legR);
  cur.hopY += alpha * (tgtHopY - cur.hopY);
  cur.squash += alpha * (tgtSquash - cur.squash);
  cur.headBob += alpha * (tgtHeadBob - cur.headBob);

  // Apply directly to DancePuppetRig transform nodes (zero heap allocations)
  const S = rig.baseSize;
  const sy = clamp(1.0 + 0.14 * cur.squash, 0.74, 1.30);
  const sx = 1.0 / sy;

  if (rig.shadow) {
    const baseShadowScale = (S * 0.27) / 100.0;
    const heightFactor = clamp(1.0 - cur.hopY * 2.25, 0.48, 1.24);
    rig.shadow.x = 0;
    rig.shadow.y = S * 0.44;
    rig.shadow.scale.set(baseShadowScale * heightFactor, baseShadowScale * heightFactor);
    rig.shadow.alpha = clamp(0.95 * heightFactor, 0.35, 1.0);
  }

  rig.pelvis.x = 0;
  rig.pelvis.y = -cur.hopY * S;
  rig.pelvis.scale.set(sx, sy);
  rig.pelvis.rotation = -cur.body;

  if (!rig.fallbackMode && rig.parts) {
    const p = rig.parts;
    p.head.rotation = -cur.head;
    p.head.y = -(0.25 + cur.headBob) * S;
    p.armL.rotation = -cur.armL;
    p.armR.rotation = -cur.armR;
    p.legL.rotation = -cur.legL;
    p.legR.rotation = -cur.legR;
  }
}
