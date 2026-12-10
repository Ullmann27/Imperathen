# Meshy-Clipbibliothek: Hauptbuch

Erzeugt von `tools/art/meshy_clip_ledger.py` aus `prototype/assets/meshy/motions/catalog.json`.
„aktiv“ heißt: ein Codepfad nennt den Clip. Gesehen im gerenderten Spiel ist eine getrennte Abnahme.

Gesamt: 656 Clips

| Status | Anzahl |
|---|---|
| aktiv (Code) | 55 |
| aktiv (Bewegungssatz) | 64 |
| namensgleich im Code, Bibliotheksnutzung nicht belegt | 8 |
| eingeplant | 322 |
| ungeeignet | 127 |
| zurückgestellt | 80 |

## aktiv (Code) (55)

| Clip | Gruppe | Sek. | Zielzustand | Beleg / Grund |
|---|---|---|---|---|
| `agree_gesture` | Interacting | 13.0 | Gesten, Zuhören, Gefühle | scripts/visuals/conversation_performance.gd, scripts/visuals/meshy_motion_library.gd, scripts/visuals/village_person.gd (+1 weitere) |
| `angry_ground_stomp` | Idle | 1.4 | Gesten, Zuhören, Gefühle | scripts/domain/story_reactions.gd |
| `boxing_guard_right_straight_kick` | Punching | 1.4 | Kampf, Abwehr, Training | scripts/visuals/village_person.gd |
| `casual_walk` | Walking | 4.2 | Gehen in Varianten | scripts/visuals/resident_walk_style.gd |
| `catching_breath` | Acting | 7.0 | Ruheposen und Wachehalten | scripts/visuals/meshy_motion_library.gd |
| `collect_object` | PickingUpItem | 6.0 | Aufheben, Ernten, Handwerk | scripts/visuals/village_person.gd, scripts/world/village_life_world.gd |
| `confused_scratch` | Idle | 11.5 | Gesten, Zuhören, Gefühle | scripts/visuals/village_person.gd |
| `dying_backwards` | Dying | 2.2 | Getroffen werden, Stürzen, Sterben | scripts/visuals/village_person.gd |
| `elbow_strike` | Punching | 2.5 | Gesten, Zuhören, Gefühle | scripts/visuals/village_person.gd |
| `face_punch_reaction` | GettingHit | 2.8 | Getroffen werden, Stürzen, Sterben | scripts/visuals/village_person.gd |
| `finger_wag_no` | Acting | 5.0 | Gesten, Zuhören, Gefühle | scripts/domain/story_reactions.gd, scripts/world/game_world.gd |
| `hand_on_hip_gesture` | Interacting | 5.0 | Gesten, Zuhören, Gefühle | scripts/domain/story_reactions.gd, scripts/visuals/village_person.gd |
| `high_kick` | Punching | 2.0 | Kampf, Abwehr, Training | scripts/domain/combat_actions.gd, scripts/visuals/character_motion.gd, scripts/visuals/natural_motion.gd (+1 weitere) |
| `idle_11` | Idle | 1.9 | Ruheposen und Wachehalten | scripts/visuals/village_person.gd |
| `idle_12` | Idle | 6.0 | Ruheposen und Wachehalten | scripts/visuals/village_person.gd |
| `idle_2` | Idle | 4.3 | Ruheposen und Wachehalten | scripts/visuals/village_person.gd |
| `idle_3` | Idle | 10.0 | Ruheposen und Wachehalten | scripts/visuals/village_person.gd |
| `idle_4` | Idle | 14.0 | Ruheposen und Wachehalten | scripts/visuals/meshy_motion_library.gd, scripts/visuals/village_person.gd |
| `idle_6` | Idle | 7.4 | Ruheposen und Wachehalten | scripts/visuals/village_person.gd |
| `idle_7` | Idle | 8.7 | Ruheposen und Wachehalten | scripts/visuals/village_person.gd |
| `idle_9` | Idle | 2.0 | Ruheposen und Wachehalten | scripts/visuals/village_person.gd |
| `left_hook_from_guard` | Punching | 1.0 | Kampf, Abwehr, Training | scripts/visuals/village_person.gd |
| `left_jab_from_guard` | Punching | 1.7 | Kampf, Abwehr, Training | scripts/visuals/village_person.gd |
| `left_uppercut_from_guard` | Punching | 1.3 | Kampf, Abwehr, Training | scripts/visuals/village_person.gd |
| `listening_gesture` | Interacting | 9.3 | Gesten, Zuhören, Gefühle | scripts/domain/story_reactions.gd, scripts/visuals/conversation_performance.gd, scripts/visuals/meshy_motion_library.gd (+1 weitere) |
| `long_breathe_and_look_around` | LookingAround | 11.3 | Gesten, Zuhören, Gefühle | scripts/visuals/village_person.gd, scripts/world/village_life_world.gd |
| `look_around_dumbfounded` | LookingAround | 6.3 | Gesten, Zuhören, Gefühle | scripts/domain/story_reactions.gd, scripts/visuals/village_person.gd |
| `male_bend_over_pick_up` | PickingUpItem | 7.2 | Aufheben, Ernten, Handwerk | scripts/visuals/meshy_motion_library.gd, scripts/visuals/village_person.gd |
| `punch_combo` | Punching | 2.5 | Kampf, Abwehr, Training | scripts/visuals/village_person.gd |
| `quick_walk` | Walking | 3.0 | Gehen in Varianten | scripts/visuals/resident_walk_style.gd |
| `right_jab_from_guard` | Punching | 2.0 | Kampf, Abwehr, Training | scripts/visuals/village_person.gd |
| `right_upper_hook_from_guard` | Punching | 1.7 | Kampf, Abwehr, Training | scripts/visuals/village_person.gd |
| `right_uppercut_from_guard` | Punching | 1.0 | Kampf, Abwehr, Training | scripts/visuals/village_person.gd |
| `short_breathe_and_look_around` | LookingAround | 7.8 | Gesten, Zuhören, Gefühle | scripts/visuals/village_person.gd |
| `shouting_angrily` | Acting | 7.2 | Gesten, Zuhören, Gefühle | scripts/domain/story_reactions.gd |
| `sit_and_drink` | Drinking | 11.2 | Hinsetzen, Aufstehen, Knien | scripts/domain/story_reactions.gd |
| `sit_finger_wag_no` | Transitioning | 4.0 | Hinsetzen, Aufstehen, Knien | scripts/domain/story_reactions.gd |
| `sit_hands_on_head_lean_back` | Transitioning | 4.8 | Hinsetzen, Aufstehen, Knien | scripts/domain/story_reactions.gd |
| `sit_lie_bed` | Transitioning | 7.6 | Hinsetzen, Aufstehen, Knien | scripts/visuals/meshy_motion_library.gd |
| `sit_thumbs_up_right` | Transitioning | 3.8 | Hinsetzen, Aufstehen, Knien | scripts/domain/story_reactions.gd |
| `sit_to_stand_transition_male` | Transitioning | 6.2 | Hinsetzen, Aufstehen, Knien | scripts/domain/story_reactions.gd |
| `sitting_answering_questions` | Interacting | 9.7 | Hinsetzen, Aufstehen, Knien | scripts/domain/story_reactions.gd |
| `sitting_clap` | Transitioning | 3.3 | Hinsetzen, Aufstehen, Knien | scripts/domain/story_reactions.gd |
| `spartan_kick` | Punching | 1.4 | Kampf, Abwehr, Training | scripts/visuals/village_person.gd |
| `spear_walk` | Walking | 1.1 | Gehen in Varianten | scripts/cinematic/i00_legion.gd |
| `stand_and_drink` | Drinking | 8.9 | Trinken | scripts/domain/story_reactions.gd |
| `stand_talking_angry` | Interacting | 20.8 | Gesten, Zuhören, Gefühle | scripts/domain/story_reactions.gd |
| `stand_to_sit_transition_male` | Transitioning | 4.7 | Hinsetzen, Aufstehen, Knien | scripts/domain/story_reactions.gd |
| `step_in_high_kick` | Punching | 1.3 | Kampf, Abwehr, Training | scripts/visuals/village_person.gd |
| `talk_with_hands_open` | Interacting | 4.0 | Gesten, Zuhören, Gefühle | scripts/domain/story_reactions.gd, scripts/visuals/conversation_performance.gd, scripts/visuals/meshy_motion_library.gd (+1 weitere) |
| `talk_with_left_hand_on_hip` | Interacting | 5.2 | Gesten, Zuhören, Gefühle | scripts/domain/story_reactions.gd |
| `talk_with_left_hand_raised` | Interacting | 4.6 | Gesten, Zuhören, Gefühle | scripts/visuals/conversation_performance.gd, scripts/visuals/meshy_motion_library.gd, scripts/visuals/village_person.gd |
| `talk_with_right_hand_open` | Interacting | 3.7 | Gesten, Zuhören, Gefühle | scripts/domain/story_reactions.gd, scripts/visuals/conversation_performance.gd, scripts/visuals/meshy_motion_library.gd (+1 weitere) |
| `walking_woman` | Walking | 1.0 | Gehen in Varianten | scripts/visuals/resident_walk_style.gd |
| `wave_one_hand` | Interacting | 4.1 | Gesten, Zuhören, Gefühle | scripts/visuals/village_person.gd |

## aktiv (Bewegungssatz) (64)

| Clip | Gruppe | Sek. | Zielzustand | Beleg / Grund |
|---|---|---|---|---|
| `air_squat` | WorkingOut | 1.9 | Springen, Spielen, Übungen | assets/meshy/motions/move_sets.json |
| `archery_aim_with_lateral_scan` | AttackingwithWeapon | 5.0 | Bogen, Wurf, Ringen | assets/meshy/motions/move_sets.json |
| `archery_shot` | AttackingwithWeapon | 5.0 | Bogen, Wurf, Ringen | assets/meshy/motions/move_sets.json |
| `archery_shot_1` | AttackingwithWeapon | 1.0 | Bogen, Wurf, Ringen | assets/meshy/motions/move_sets.json |
| `archery_shot_2` | AttackingwithWeapon | 3.7 | Bogen, Wurf, Ringen | assets/meshy/motions/move_sets.json |
| `archery_shot_3` | AttackingwithWeapon | 0.7 | Bogen, Wurf, Ringen | assets/meshy/motions/move_sets.json |
| `big_wave_hello` | Interacting | 5.3 | Gesten, Zuhören, Gefühle | assets/meshy/motions/move_sets.json |
| `block1` | Blocking | 3.5 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `block3` | Blocking | 1.5 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `boxing_warm_up` | Acting | 6.3 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `call_gesture` | Acting | 7.5 | Gesten, Zuhören, Gefühle | assets/meshy/motions/move_sets.json |
| `carry_heavy_object_walk` | Walking | 6.5 | Tragen und Schieben | assets/meshy/motions/move_sets.json |
| `carry_water_bucket_walk` | Walking | 9.3 | Tragen und Schieben | assets/meshy/motions/move_sets.json |
| `chair_sit_idle_female` | Idle | 11.3 | Hinsetzen, Aufstehen, Knien | assets/meshy/motions/move_sets.json |
| `chair_sit_idle_male` | Idle | 10.7 | Hinsetzen, Aufstehen, Knien | assets/meshy/motions/move_sets.json |
| `charged_slash` | AttackingwithWeapon | 2.2 | Laufen, Ansturm, Ausrutschen | assets/meshy/motions/move_sets.json |
| `charged_upward_slash` | Punching | 3.2 | Laufen, Ansturm, Ausrutschen | assets/meshy/motions/move_sets.json |
| `climb_up_rope` | Climbing | 2.6 |  | assets/meshy/motions/move_sets.json |
| `climbing_up_wall` | Climbing | 2.0 |  | assets/meshy/motions/move_sets.json |
| `combat_idel` | AttackingwithWeapon | 1.7 | Ruheposen und Wachehalten | assets/meshy/motions/move_sets.json |
| `counterstrike` | Punching | 6.5 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `crouch_and_push_forward` | Pushing | 3.7 | Tragen und Schieben | assets/meshy/motions/move_sets.json |
| `crouchlookaroundbow` | Idle | 5.8 | Gesten, Zuhören, Gefühle | assets/meshy/motions/move_sets.json |
| `dodge_and_counter` | Punching | 9.3 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `double_combo_attack` | AttackingwithWeapon | 2.8 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `formal_bow` | Interacting | 7.7 | Gesten, Zuhören, Gefühle | assets/meshy/motions/move_sets.json |
| `gentlemans_bow` | Interacting | 7.3 | Gesten, Zuhören, Gefühle | assets/meshy/motions/move_sets.json |
| `idle_5` | Idle | 1.8 | Ruheposen und Wachehalten | assets/meshy/motions/move_sets.json |
| `jump_and_grab_wall` | Climbing | 1.3 |  | assets/meshy/motions/move_sets.json |
| `jump_attack` | AttackingwithWeapon | 5.9 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `jump_over_obstacle` | Jumping | 2.0 |  | assets/meshy/motions/move_sets.json |
| `jump_push_up` | WorkingOut | 1.2 | Springen, Spielen, Übungen | assets/meshy/motions/move_sets.json |
| `jumping_jacks` | WorkingOut | 1.1 | Springen, Spielen, Übungen | assets/meshy/motions/move_sets.json |
| `ladder_climb_loop` | Climbing | 1.6 |  | assets/meshy/motions/move_sets.json |
| `left_short_hook_from_guard` | Punching | 1.3 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `left_slash` | AttackingwithWeapon | 3.2 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `leg_sweep` | Punching | 2.5 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `lower_weapon_look_raise` | LookingAround | 5.2 | Gesten, Zuhören, Gefühle | assets/meshy/motions/move_sets.json |
| `punch_combo_1` | Punching | 2.2 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `punch_combo_2` | Punching | 5.0 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `push_and_walk_forward` | Pushing | 8.0 | Tragen und Schieben | assets/meshy/motions/move_sets.json |
| `push_up` | WorkingOut | 1.5 | Springen, Spielen, Übungen | assets/meshy/motions/move_sets.json |
| `regular_jump` | Jumping | 1.9 | Springen, Spielen, Übungen | assets/meshy/motions/move_sets.json |
| `right_hand_sword_slash` | Punching | 1.5 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `roll_dodge` | Transitioning | 1.8 | Getroffen werden, Stürzen, Sterben | assets/meshy/motions/move_sets.json |
| `roundhouse_kick` | Punching | 2.7 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `shield_push_left` | Punching | 2.4 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `simple_kick` | AttackingwithWeapon | 2.3 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `sit_cross_legged_on_floor` | Transitioning | 2.5 | Hinsetzen, Aufstehen, Knien | assets/meshy/motions/move_sets.json |
| `situps` | WorkingOut | 2.3 | Hinsetzen, Aufstehen, Knien | assets/meshy/motions/move_sets.json |
| `sleep_normally` | Sleeping | 1.7 | Liegen, Schlafen, Aufwachen | assets/meshy/motions/move_sets.json |
| `stand_and_chat` | Interacting | 5.2 | Gesten, Zuhören, Gefühle | assets/meshy/motions/move_sets.json |
| `stand_dodge` | Transitioning | 1.4 | Getroffen werden, Stürzen, Sterben | assets/meshy/motions/move_sets.json |
| `stand_dodge_1` | Transitioning | 1.3 | Getroffen werden, Stürzen, Sterben | assets/meshy/motions/move_sets.json |
| `swim_forward` | Swimming | 4.5 | Schwimmen | assets/meshy/motions/move_sets.json |
| `swim_idle` | Swimming | 3.0 | Schwimmen | assets/meshy/motions/move_sets.json |
| `swimming_to_edge` | Swimming | 5.0 | Schwimmen | assets/meshy/motions/move_sets.json |
| `sword_parry` | Blocking | 1.8 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `sword_parry_backward` | Blocking | 1.3 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `thrust_slash` | AttackingwithWeapon | 3.0 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `triple_combo_attack` | AttackingwithWeapon | 4.3 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `two_handed_parry` | Blocking | 1.3 | Kampf, Abwehr, Training | assets/meshy/motions/move_sets.json |
| `walk_backward_with_bow_aimed` | AttackingwithWeapon | 1.5 | Bogen, Wurf, Ringen | assets/meshy/motions/move_sets.json |
| `walk_forward_with_bow_aimed` | AttackingwithWeapon | 1.2 | Bogen, Wurf, Ringen | assets/meshy/motions/move_sets.json |

## namensgleich im Code, Bibliotheksnutzung nicht belegt (8)

| Clip | Gruppe | Sek. | Zielzustand | Beleg / Grund |
|---|---|---|---|---|
| `alert` | LookingAround | 4.0 | Gesten, Zuhören, Gefühle | scripts/domain/npc_behavior.gd, scripts/domain/village_economy.gd, scripts/domain/western_wildlife.gd (+3 weitere) |
| `attack` | AttackingwithWeapon | 2.8 | Kampf, Abwehr, Training | scripts/battle/battle_model.gd, scripts/city_support_panel.gd, scripts/city_trade.gd (+25 weitere) |
| `block2` | Blocking | 1.6 | Kampf, Abwehr, Training | scripts/visuals/village_person.gd |
| `dead` | Dying | 3.0 | Getroffen werden, Stürzen, Sterben | scripts/battle/battle_model.gd, scripts/battle/soldier_life.gd, scripts/battle/soldier_roster.gd (+7 weitere) |
| `idle` | Idle | 4.0 | Ruheposen und Wachehalten | scripts/battle/battle_model.gd, scripts/character_core/locomotion_graph.gd, scripts/cinematic/i00_host.gd (+47 weitere) |
| `shrug` | Interacting | 2.0 | Gesten, Zuhören, Gefühle | scripts/domain/story_reactions.gd, scripts/visuals/village_person.gd |
| `sleep` | Sleeping | 5.7 | Liegen, Schlafen, Aufwachen | scripts/domain/city_life.gd, scripts/domain/world_clock.gd |
| `victory` | Acting | 8.5 | Gesten, Zuhören, Gefühle | scripts/battle/battle_model.gd, scripts/battle/soldier_life.gd, scripts/city_trade.gd (+4 weitere) |

## eingeplant (322)

| Clip | Gruppe | Sek. | Zielzustand | Beleg / Grund |
|---|---|---|---|---|
| `alert_quick_turn_right` | TurningAround | 2.8 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `angry_ground_stomp_1` | Idle | 1.4 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `angry_ground_stomp_2` | Idle | 1.8 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `angry_stomp` | Interacting | 8.0 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `angry_to_tantrum_sit` | Transitioning | 8.5 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `arise` | LookingAround | 1.8 | Liegen, Schlafen, Aufwachen | Familie im Haus, Kranke, Wachablösung |
| `axe_breathe_and_look_around` | LookingAround | 11.3 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `axe_spin_attack` | AttackingwithWeapon | 2.5 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `axe_stance` | Transitioning | 6.1 | Ruheposen und Wachehalten | alle Menschen; Wachen und Kämpfer |
| `back_jump` | Jumping | 0.9 | Springen, Spielen, Übungen | Kinder, Rekruten im Training |
| `back_jump_b` | Jumping | 0.9 | Springen, Spielen, Übungen | Kinder, Rekruten im Training |
| `backleft_run` | Running | 0.8 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `backleft_run_b` | Running | 0.8 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `backright_run` | Running | 0.6 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `backright_run_b` | Running | 0.6 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `behit_flyup` | GettingHit | 1.5 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `behit_flyup_b` | GettingHit | 1.5 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `block10` | Blocking | 0.5 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `block4` | Blocking | 1.5 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `block5` | Blocking | 2.5 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `block6` | Blocking | 1.7 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `block8` | Blocking | 1.6 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `block9` | Blocking | 2.8 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `boxing_guard_prep_straight_punch` | Punching | 4.0 | Kampf, Abwehr, Training | Faustkampf (pugilatus) in Arena und Training |
| `boxing_guard_step_knee_strike` | Punching | 2.5 | Kampf, Abwehr, Training | Faustkampf (pugilatus) in Arena und Training |
| `boxing_practice` | Punching | 6.8 | Kampf, Abwehr, Training | Faustkampf (pugilatus) in Arena und Training |
| `boxing_practice_b` | Punching | 6.8 | Kampf, Abwehr, Training | Faustkampf (pugilatus) in Arena und Training |
| `burpee_exercise` | Acting | 3.2 | Springen, Spielen, Übungen | Rekruten im Training |
| `carry_heavy_object_walk_b` | Walking | 6.5 | Tragen und Schieben | Träger, Bauern, Baustelle, Wasserholen |
| `carry_water_bucket_walk_b` | Walking | 9.3 | Tragen und Schieben | Träger, Bauern, Baustelle, Wasserholen |
| `casual_walk_b` | Walking | 4.2 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `charged_axe_chop` | AttackingwithWeapon | 7.7 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `cheer_with_both_hands` | Interacting | 2.9 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `cheer_with_both_hands_1` | Interacting | 2.2 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `cheer_with_both_hands_up` | Interacting | 1.9 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `cheer_with_one_hand_up` | Interacting | 1.7 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `chest_pound_taunt` | Transitioning | 4.8 | Gesten, Zuhören, Gefühle | Arenakämpfer, Herausforderung |
| `clapping_run` | Acting | 13.7 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `combat_idle_turn_left` | TurningAround | 1.3 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `confident_strut` | Walking | 2.7 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `confident_strut_b` | Walking | 2.7 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `cough_while_sleeping` | Sleeping | 1.7 | Liegen, Schlafen, Aufwachen | Familie im Haus, Kranke, Wachablösung |
| `crouch_and_step_back` | Acting | 2.7 | Anlaufen, Abbremsen, Zurückweichen | alle Menschen |
| `crouch_charge_and_throw` | Acting | 7.7 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `crouch_pull_and_throw` | AttackingwithWeapon | 5.8 | Bogen, Wurf, Ringen | Jäger, Bogenschützen, Ringkampf in der Arena |
| `crouch_walk_left_with_torch` | CrouchWalking | 1.1 | Ruheposen und Wachehalten | Nachtwache mit Fackel |
| `crouch_walk_left_with_torch_b` | CrouchWalking | 1.1 | Ruheposen und Wachehalten | Nachtwache mit Fackel |
| `crouch_walk_right_with_torch` | CrouchWalking | 1.1 | Ruheposen und Wachehalten | Nachtwache mit Fackel |
| `crouch_walk_right_with_torch_b` | CrouchWalking | 1.1 | Ruheposen und Wachehalten | Nachtwache mit Fackel |
| `crouch_walk_with_torch` | CrouchWalking | 1.1 | Ruheposen und Wachehalten | Nachtwache mit Fackel |
| `depressed_full_turn_left` | TurningAround | 8.8 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `discuss_while_moving` | Interacting | 8.0 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `double_blade_spin` | AttackingwithWeapon | 5.7 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `double_kick_forward` | Acting | 2.6 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `dozing_elderly` | Idle | 10.8 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `draw_and_shoot_from_back` | AttackingwithWeapon | 7.8 | Bogen, Wurf, Ringen | Jäger, Bogenschützen; Name nennt Schuss, Bogen vor Einsatz am Bild prüfen |
| `draw_and_shoot_from_back_1` | AttackingwithWeapon | 7.8 | Bogen, Wurf, Ringen | Jäger, Bogenschützen; Name nennt Schuss, Bogen vor Einsatz am Bild prüfen |
| `draw_and_shoot_from_back_2` | AttackingwithWeapon | 5.0 | Bogen, Wurf, Ringen | Jäger, Bogenschützen; Name nennt Schuss, Bogen vor Einsatz am Bild prüfen |
| `draw_and_shoot_left` | AttackingwithWeapon | 5.3 | Bogen, Wurf, Ringen | Jäger, Bogenschützen; Name nennt Schuss, Bogen vor Einsatz am Bild prüfen |
| `elderly_shaky_walk` | Walking | 2.8 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `elderly_shaky_walk_b` | Walking | 2.8 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `excited_walk_female` | Acting | 9.7 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `excited_walk_male` | Acting | 10.7 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `face_punch_reaction_1` | GettingHit | 4.5 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `face_punch_reaction_2` | GettingHit | 5.6 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `fall_dead_from_abdominal_injury` | Dying | 3.5 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `falling_down` | Transitioning | 2.3 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `female_bend_over_pick_up_inspect` | PickingUpItem | 3.8 | Aufheben, Ernten, Handwerk | Bauern, Mutter, Schmied, Kinder |
| `female_bow_charge_left_hand` | Running | 0.5 | Bogen, Wurf, Ringen | Jäger, Bogenschützen; Name nennt Schuss, Bogen vor Einsatz am Bild prüfen |
| `female_bow_charge_left_hand_b` | Running | 0.5 | Bogen, Wurf, Ringen | Jäger, Bogenschützen; Name nennt Schuss, Bogen vor Einsatz am Bild prüfen |
| `female_crouch_pick_fruit_basket_stand` | PickingUpItem | 7.1 | Aufheben, Ernten, Handwerk | Bauern, Mutter, Schmied, Kinder |
| `female_crouch_pick_throw_forward` | PickingUpItem | 4.9 | Aufheben, Ernten, Handwerk | Bauern, Mutter, Schmied, Kinder |
| `female_crouch_pick_up_place_side` | PickingUpItem | 9.5 | Aufheben, Ernten, Handwerk | Bauern, Mutter, Schmied, Kinder |
| `female_head_down_charge` | Running | 0.5 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `female_run_forward_pick_up_right` | PickingUpItem | 1.2 | Aufheben, Ernten, Handwerk | Bauern, Mutter, Schmied, Kinder |
| `female_stand_pick_fruit_basket` | PickingUpItem | 6.2 | Aufheben, Ernten, Handwerk | Bauern, Mutter, Schmied, Kinder |
| `female_throwing_stance_charge` | Running | 0.5 | Ruheposen und Wachehalten | alle Menschen; Wachen und Kämpfer |
| `female_throwing_stance_charge_b` | Running | 0.5 | Ruheposen und Wachehalten | alle Menschen; Wachen und Kämpfer |
| `female_walk_pick_put_in_pocket` | PickingUpItem | 9.5 | Aufheben, Ernten, Handwerk | Bauern, Mutter, Schmied, Kinder |
| `forwardleft_run_fight` | Transitioning | 0.6 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `forwardleft_run_fight_b` | Transitioning | 0.6 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `forwardright_run_fight` | Transitioning | 0.6 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `forwardright_run_fight_b` | Transitioning | 0.6 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `frustrated_turn_right` | TurningAround | 1.2 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `grip_and_throw_down` | Acting | 4.7 | Bogen, Wurf, Ringen | Jäger, Bogenschützen, Ringkampf in der Arena |
| `groan_holding_stomach_in_sleep` | Sleeping | 2.2 | Liegen, Schlafen, Aufwachen | Familie im Haus, Kranke, Wachablösung |
| `gunshot_reaction` | GettingHit | 3.0 | Getroffen werden, Stürzen, Sterben | Pfeil- oder Speertreffer; Name nennt Schuss, Bewegung vor Einsatz am Bild prüfen |
| `half_squat_with_thumb_up` | Acting | 3.7 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `happy_jump_female` | Acting | 9.8 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `happy_jump_male` | Acting | 9.8 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `happy_sway_standing` | Acting | 10.0 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `head_hold_in_pain` | Acting | 3.7 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `headache_relief` | Interacting | 4.8 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `heavy_hammer_swing` | AttackingwithWeapon | 1.8 | Aufheben, Ernten, Handwerk | Bauern, Mutter, Schmied, Kinder |
| `hello_run` | Running | 2.4 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `hello_run_b` | Running | 2.4 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `hit_in_back_while_running` | Acting | 2.5 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `hit_reaction` | GettingHit | 1.6 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `hit_reaction_1` | GettingHit | 1.2 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `hit_reaction_to_waist` | Transitioning | 1.6 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `hit_reaction_with_bow` | Blocking | 2.0 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `hop_with_arms_raised` | Acting | 2.3 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `idle_1` | Idle | 1.9 | Ruheposen und Wachehalten | alle Menschen; Wachen und Kämpfer |
| `idle_10` | Idle | 3.7 | Ruheposen und Wachehalten | alle Menschen; Wachen und Kämpfer |
| `idle_13` | Idle | 11.4 | Ruheposen und Wachehalten | alle Menschen; Wachen und Kämpfer |
| `idle_14` | Idle | 7.5 | Ruheposen und Wachehalten | alle Menschen; Wachen und Kämpfer |
| `idle_15` | Idle | 7.0 | Ruheposen und Wachehalten | alle Menschen; Wachen und Kämpfer |
| `idle_8` | Idle | 8.0 | Ruheposen und Wachehalten | alle Menschen; Wachen und Kämpfer |
| `idle_step_turn_left` | TurningAround | 1.0 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `idle_to_push_up` | WorkingOut | 2.6 | Ruheposen und Wachehalten | alle Menschen; Wachen und Kämpfer |
| `idle_torch_turn_left` | TurningAround | 1.3 | Ruheposen und Wachehalten | Nachtwache mit Fackel |
| `idle_turn_left` | TurningAround | 0.9 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `idle_turn_right` | TurningAround | 1.1 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `indoor_play` | Acting | 6.5 | Springen, Spielen, Übungen | Kinderspiel (Seil, Ball) |
| `injured_walk` | Walking | 8.7 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `injured_walk_b` | Walking | 8.7 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `injured_walk_backward` | Walking | 1.6 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `injured_walk_backward_b` | Walking | 1.6 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `joyful_dance_with_hand_sway` | Acting | 6.5 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `jump_and_slam_back_down` | Acting | 2.7 | Springen, Spielen, Übungen | Kinder, Rekruten im Training |
| `jump_rope` | Acting | 8.5 | Springen, Spielen, Übungen | Kinderspiel (Seil, Ball) |
| `jump_run` | Running | 2.0 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `jump_run_b` | Running | 2.0 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `jump_with_arms_and_legs_open` | Jumping | 2.5 | Springen, Spielen, Übungen | Kinder, Rekruten im Training |
| `jump_with_arms_open` | Jumping | 3.7 | Springen, Spielen, Übungen | Kinder, Rekruten im Training |
| `jumping_down` | Jumping | 3.3 | Springen, Spielen, Übungen | Kinder, Rekruten im Training |
| `jumping_punch` | PerformingStunt | 2.7 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `kick_a_soccer_ball` | Acting | 1.6 | Springen, Spielen, Übungen | Kinderspiel (Seil, Ball) |
| `kneel_on_one_knee_and_stand` | Transitioning | 2.5 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `knock_down` | Dying | 2.5 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `knock_down_1` | Dying | 3.3 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `kung_fu_punch` | Punching | 7.3 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `large_step_then_high_kick` | Acting | 2.0 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `lean_forward_sprint` | Running | 0.6 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `lean_forward_sprint_b` | Running | 0.6 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `left_hand_bitten_step_back` | Acting | 4.0 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `lie_back_leg_swing` | Transitioning | 2.4 | Liegen, Schlafen, Aufwachen | Familie im Haus, Kranke, Wachablösung |
| `lie_down_hands_spread` | Sleeping | 3.7 | Liegen, Schlafen, Aufwachen | Familie im Haus, Kranke, Wachablösung |
| `lie_on_chair_sunbathe_and_sleep` | Sleeping | 11.5 | Liegen, Schlafen, Aufwachen | Familie im Haus, Kranke, Wachablösung |
| `limping_walk` | Walking | 3.5 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `limping_walk_1` | Walking | 1.5 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `limping_walk_1_b` | Walking | 4.0 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `limping_walk_2` | Walking | 2.4 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `limping_walk_2_b` | Walking | 2.4 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `limping_walk_3` | Walking | 2.9 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `limping_walk_3_b` | Walking | 2.9 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `limping_walk_b` | Walking | 3.5 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `look_back_and_sit` | Transitioning | 2.3 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `lunge_roundhouse_kick` | Punching | 3.0 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `lunge_roundhouse_kick_b` | Punching | 3.0 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `lunge_spin_kick` | Punching | 1.6 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `male_head_down_charge` | Running | 0.5 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `male_run_forward_pick_up_left` | PickingUpItem | 1.2 | Aufheben, Ernten, Handwerk | Bauern, Mutter, Schmied, Kinder |
| `mirror_viewing` | Idle | 7.3 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `motivational_cheer` | Interacting | 9.0 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `neck_slashing_gesture` | Acting | 4.2 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `open_door` | Interacting | 5.2 | Tür öffnen | alle Menschen an Haustüren |
| `open_door_1` | Interacting | 5.2 | Tür öffnen | alle Menschen an Haustüren |
| `open_door_2` | Interacting | 9.7 | Tür öffnen | alle Menschen an Haustüren |
| `open_door_3` | Interacting | 10.8 | Tür öffnen | alle Menschen an Haustüren |
| `open_door_4` | Interacting | 8.1 | Tür öffnen | alle Menschen an Haustüren |
| `over_shoulder_throw` | Acting | 4.3 | Bogen, Wurf, Ringen | Jäger, Bogenschützen, Ringkampf in der Arena |
| `personalized_gesture` | Interacting | 2.0 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `proud_strut` | Walking | 4.5 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `proud_strut_b` | Walking | 4.5 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `pull_radish` | PickingUpItem | 4.7 | Aufheben, Ernten, Handwerk | Bauern, Mutter, Schmied, Kinder |
| `punch_combo_3` | Punching | 3.3 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `punch_combo_4` | Punching | 3.8 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `punch_combo_5` | Punching | 3.8 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `punch_forward_with_both_fists` | Punching | 3.5 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `punch_pose` | Acting | 4.3 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `push_forward_and_stop` | Pushing | 2.6 | Tragen und Schieben | Träger, Bauern, Baustelle, Wasserholen |
| `push_up_to_idle` | WorkingOut | 3.1 | Ruheposen und Wachehalten | alle Menschen; Wachen und Kämpfer |
| `quick_step_and_spin_dodge` | Acting | 1.2 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `reaping_swing` | Transitioning | 5.9 | Aufheben, Ernten, Handwerk | Bauern, Mutter, Schmied, Kinder |
| `relax_arms_then_strike_battle_pose` | Acting | 4.0 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `rhythmic_dance` | Dancing | 7.0 | Feste und Tanz | Dorffest; vor Einsatz am Bild prüfen, ob die Bewegung zeitlos wirkt |
| `roll_dodge_1` | Transitioning | 1.3 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `roll_dodge_2` | Transitioning | 2.0 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `roll_dodge_3` | Transitioning | 1.6 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `roll_dodge_4` | Transitioning | 3.1 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `run_2` | Running | 0.7 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_3` | Running | 0.8 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_and_jump` | Jumping | 2.3 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast` | Running | 0.5 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_10` | Running | 0.8 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_10_b` | Running | 0.8 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_2` | Running | 0.5 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_2_b` | Running | 0.5 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_3` | Running | 0.7 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_3_b` | Running | 0.7 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_4` | Running | 0.7 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_4_b` | Running | 0.7 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_5` | Running | 1.8 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_5_b` | Running | 1.8 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_6` | Running | 0.8 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_6_b` | Running | 0.8 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_7` | Running | 0.9 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_7_b` | Running | 0.9 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_8` | Running | 0.7 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_8_b` | Running | 0.7 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_9` | Running | 0.6 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_fast_9_b` | Running | 0.6 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_jump_and_roll` | PerformingStunt | 3.4 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `run_sharp_turn_right` | TurningAround | 1.2 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `run_to_walk_transition` | Walking | 2.3 | Anlaufen, Abbremsen, Zurückweichen | alle Menschen |
| `run_to_walk_transition_b` | Walking | 2.3 | Anlaufen, Abbremsen, Zurückweichen | alle Menschen |
| `run_turn_left` | TurningAround | 1.6 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `run_turn_right` | TurningAround | 1.6 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `scheming_hand_rub` | Interacting | 3.3 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `seated_fist_pump` | Interacting | 3.3 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `shot_and_blown_back` | Dying | 2.7 | Getroffen werden, Stürzen, Sterben | Pfeil- oder Speertreffer; Name nennt Schuss, Bewegung vor Einsatz am Bild prüfen |
| `shot_and_fall_backward` | Dying | 3.5 | Getroffen werden, Stürzen, Sterben | Pfeil- oder Speertreffer; Name nennt Schuss, Bewegung vor Einsatz am Bild prüfen |
| `shot_and_fall_forward` | Dying | 2.2 | Getroffen werden, Stürzen, Sterben | Pfeil- oder Speertreffer; Name nennt Schuss, Bewegung vor Einsatz am Bild prüfen |
| `shot_and_slow_fall_backward` | Dying | 4.4 | Getroffen werden, Stürzen, Sterben | Pfeil- oder Speertreffer; Name nennt Schuss, Bewegung vor Einsatz am Bild prüfen |
| `shot_in_the_back_and_fall` | GettingHit | 4.7 | Getroffen werden, Stürzen, Sterben | Pfeil- oder Speertreffer; Name nennt Schuss, Bewegung vor Einsatz am Bild prüfen |
| `show_both_arm_muscles` | Acting | 1.9 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `side_jumps_in_horse_stance` | Acting | 7.3 | Ruheposen und Wachehalten | alle Menschen; Wachen und Kämpfer |
| `sit_and_doze_off` | Sleeping | 17.3 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `sit_cheer_with_left_hand` | Interacting | 2.7 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `sit_cross_legged` | Transitioning | 9.5 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `sit_dodge` | Transitioning | 8.9 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `sit_on_chair_arms_crossed` | Transitioning | 2.4 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `sit_shout_hands_on_mouth` | Transitioning | 2.0 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `sit_to_stand_transition_female` | Transitioning | 4.7 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `sit_to_standtransition_female_2` | Transitioning | 2.3 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `skill_1` | Acting | 1.1 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `skill_2` | Acting | 1.3 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `skill_3` | Acting | 1.6 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `skip_forward` | Walking | 2.8 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `skip_forward_b` | Walking | 2.8 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `slap_reaction` | GettingHit | 4.8 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `sleep_on_desk` | Sleeping | 23.8 | Liegen, Schlafen, Aufwachen | Familie im Haus, Kranke, Wachablösung |
| `slide_light` | Running | 1.5 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `slide_right` | Running | 1.7 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `sliding_rool` | Running | 2.7 | Laufen, Ansturm, Ausrutschen | Ausrutschen auf nassem Boden |
| `sliding_stumble` | Running | 11.4 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `sneaky_walk` | Walking | 2.8 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `sneaky_walk_b` | Walking | 2.8 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `spear_walk_b` | Walking | 1.1 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `spin_down_and_stand_up` | Transitioning | 8.0 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `sprint_and_sudden_stop` | Running | 2.0 | Anlaufen, Abbremsen, Zurückweichen | alle Menschen |
| `stand_cheer_and_sit_down` | Interacting | 3.5 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `stand_clap_and_sit_down` | Interacting | 4.2 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `stand_dodge_2` | Transitioning | 2.3 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `stand_dodge_3` | Transitioning | 4.3 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `stand_to_side_lying` | Transitioning | 9.7 | Liegen, Schlafen, Aufwachen | Familie im Haus, Kranke, Wachablösung |
| `stand_up_1` | Transitioning | 8.3 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `stand_up_10` | Transitioning | 7.7 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `stand_up_2` | Transitioning | 3.1 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `stand_up_3` | Transitioning | 6.0 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `stand_up_4` | Transitioning | 1.7 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `stand_up_5` | Transitioning | 11.4 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `stand_up_6` | Transitioning | 6.7 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `stand_up_7` | Transitioning | 2.7 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `stand_up_8` | Transitioning | 2.3 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `stand_up_9` | Transitioning | 2.4 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `stand_wave_and_sit_down` | Interacting | 3.5 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `standard_forward_charge` | Running | 0.6 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `standard_forward_charge_b` | Running | 0.6 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `step_back` | Walking | 0.9 | Anlaufen, Abbremsen, Zurückweichen | alle Menschen |
| `step_forward_and_push` | Pushing | 4.7 | Tragen und Schieben | Träger, Bauern, Baustelle, Wasserholen |
| `step_right_for_exercise` | Acting | 2.5 | Springen, Spielen, Übungen | Kinder, Rekruten im Training |
| `step_step_turn_kick` | Acting | 2.0 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `step_to_sit_transition` | Transitioning | 5.7 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `strangled_and_fall_forward` | Dying | 9.3 | Getroffen werden, Stürzen, Sterben | Kampffiguren und angegriffene Dorfbewohner |
| `stumble_walk` | Walking | 2.6 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `stumble_walk_b` | Walking | 2.6 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `sweep_kick` | PerformingStunt | 4.0 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `sweeping_kick` | Punching | 2.3 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `sword_and_shield_alert_turn_left` | TurningAround | 1.3 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `sword_and_shield_alert_turn_right` | TurningAround | 3.3 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `sword_judgment` | AttackingwithWeapon | 4.3 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `sword_parry_backward_1` | Blocking | 1.4 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `sword_parry_backward_2` | Blocking | 0.5 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `sword_parry_backward_3` | Blocking | 0.8 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `sword_parry_backward_4` | Blocking | 0.7 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `sword_parry_backward_5` | Blocking | 3.0 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `sword_shout` | Acting | 6.2 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `talk_passionately` | Interacting | 10.3 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `thoughtful_walk` | Walking | 4.7 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `torch_look_around` | LookingAround | 9.3 | Ruheposen und Wachehalten | Nachtwache mit Fackel |
| `toss_and_turn` | Sleeping | 17.6 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `touch_and_run` | Running | 3.2 | Laufen, Ansturm, Ausrutschen | Kinder, Boten, Legionäre im Ansturm |
| `unsteady_walk` | Walking | 3.0 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `unsteady_walk_b` | Walking | 3.0 | Verletzt, krank, alt oder betrunken | Verwundete, Alte, Gäste der Taberna |
| `victory_cheer` | Acting | 9.3 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `victory_fist_pump` | Acting | 1.5 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `wake_up_and_look_up` | Sleeping | 3.5 | Liegen, Schlafen, Aufwachen | Familie im Haus, Kranke, Wachablösung |
| `walk_backward` | Walking | 0.9 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `walk_backward_b` | Walking | 0.9 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `walk_backward_with_bow` | Walking | 1.5 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `walk_backward_with_bow_1` | Walking | 1.5 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `walk_backward_with_bow_1_b` | Walking | 1.5 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `walk_backward_with_bow_aimed_b` | AttackingwithWeapon | 1.5 | Bogen, Wurf, Ringen | Jäger, Bogenschützen; Name nennt Schuss, Bogen vor Einsatz am Bild prüfen |
| `walk_backward_with_bow_b` | Walking | 1.5 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `walk_backward_with_sword` | Walking | 1.3 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `walk_backward_with_sword_b` | Walking | 1.3 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `walk_backward_with_sword_shield` | Walking | 1.3 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `walk_fight_back` | Walking | 1.7 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `walk_fight_back_b` | Walking | 1.7 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `walk_fight_forward` | Walking | 1.7 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `walk_fight_forward_b` | Walking | 1.7 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `walk_forward_with_bow_aimed_b` | AttackingwithWeapon | 1.2 | Bogen, Wurf, Ringen | Jäger, Bogenschützen; Name nennt Schuss, Bogen vor Einsatz am Bild prüfen |
| `walk_slowly_and_look_around` | LookingAround | 23.8 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `walk_to_sit` | Transitioning | 8.3 | Hinsetzen, Aufstehen, Knien | Familie, Dorfbewohner, Gäste der Taberna |
| `walk_turn_left` | TurningAround | 2.0 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `walk_turn_left_with_weapon` | TurningAround | 2.2 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `walk_turn_right` | TurningAround | 2.2 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `walk_turn_right_female` | TurningAround | 3.7 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `walk_turn_right_idle_style` | TurningAround | 1.1 | Drehen auf der Stelle und im Gehen | alle Menschen; Wachen mit Fackel oder Schild nach Ausrüstung |
| `walking_2` | Walking | 1.2 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `walking_2_b` | Walking | 1.2 | Gehen in Varianten | rollengerecht: stolz (Offiziere), schleichend, rückwärts, Frauen |
| `walking_scan_with_sudden_look_back` | LookingAround | 6.7 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `wave_for_help` | Interacting | 5.0 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `wave_for_help_1` | Interacting | 0.5 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `wave_for_help_2` | Interacting | 1.5 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `wave_for_help_3` | Interacting | 3.2 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `wave_for_help_4` | Interacting | 4.7 | Gesten, Zuhören, Gefühle | sprechende Figuren, Zuschauer der Arena, Familie |
| `weapon_combo` | Punching | 3.7 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `weapon_combo_1` | Punching | 3.5 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |
| `weapon_combo_2` | AttackingwithWeapon | 4.5 | Kampf, Abwehr, Training | Arena- und Kampffiguren, Legionstraining |

## zurückgestellt (80)

| Clip | Gruppe | Sek. | Zielzustand | Beleg / Grund |
|---|---|---|---|---|
| `bar_hang_idle` | HangingfromLedge | 4.7 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `cautious_crouch_walk_backward` | CrouchWalking | 1.3 |  | Erst mit Schleich- oder Deckungssystem (Nachtwache, Kundschafter) |
| `cautious_crouch_walk_backward_b` | CrouchWalking | 1.3 |  | Erst mit Schleich- oder Deckungssystem (Nachtwache, Kundschafter) |
| `cautious_crouch_walk_forward` | CrouchWalking | 1.1 |  | Erst mit Schleich- oder Deckungssystem (Nachtwache, Kundschafter) |
| `cautious_crouch_walk_forward_b` | CrouchWalking | 1.1 |  | Erst mit Schleich- oder Deckungssystem (Nachtwache, Kundschafter) |
| `cautious_crouch_walk_left` | CrouchWalking | 1.2 |  | Erst mit Schleich- oder Deckungssystem (Nachtwache, Kundschafter) |
| `cautious_crouch_walk_left_b` | CrouchWalking | 1.2 |  | Erst mit Schleich- oder Deckungssystem (Nachtwache, Kundschafter) |
| `cautious_crouch_walk_right` | CrouchWalking | 1.3 |  | Erst mit Schleich- oder Deckungssystem (Nachtwache, Kundschafter) |
| `cautious_crouch_walk_right_b` | CrouchWalking | 1.3 |  | Erst mit Schleich- oder Deckungssystem (Nachtwache, Kundschafter) |
| `climb_attempt_and_fall` | FallingFreely | 1.5 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `climb_attempt_and_fall_1` | FallingFreely | 0.8 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `climb_attempt_and_fall_2` | FallingFreely | 0.8 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `climb_attempt_and_fall_3` | FallingFreely | 4.3 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `climb_attempt_and_fall_4` | FallingFreely | 0.6 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `climb_attempt_and_fall_5` | FallingFreely | 1.2 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `climb_left_with_both_limbs` | Climbing | 1.2 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `climb_left_with_both_limbs_b` | Climbing | 1.2 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `climb_right_with_both_limbs` | Climbing | 1.2 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `climb_right_with_both_limbs_b` | Climbing | 1.2 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `climb_stairs` | Climbing | 2.9 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `climbing_down_wall` | Climbing | 2.0 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `crawl_and_look_back` | LookingAround | 6.9 |  | Erst mit Schleich- oder Deckungssystem (Nachtwache, Kundschafter) |
| `crawl_backward` | Walking | 1.0 |  | Erst mit Schleich- oder Deckungssystem (Nachtwache, Kundschafter) |
| `crawl_backward_b` | Walking | 1.0 |  | Erst mit Schleich- oder Deckungssystem (Nachtwache, Kundschafter) |
| `dive_down_and_land` | FallingFreely | 1.6 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `dive_down_and_land_1` | FallingFreely | 0.4 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `dive_down_and_land_b` | FallingFreely | 3.1 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `fall_1` | FallingFreely | 4.5 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `fall_2` | FallingFreely | 0.7 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `fall_3` | FallingFreely | 1.3 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `fall_4` | FallingFreely | 4.0 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `fall_down` | HangingfromLedge | 4.7 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `fall_from_bar` | HangingfromLedge | 1.3 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `fast_ladder_climb` | Climbing | 0.7 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `fast_stair_climb` | Climbing | 0.7 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `grab_bar_and_swing_forward` | HangingfromLedge | 2.5 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `grab_wall_midair_idle` | HangingfromLedge | 2.0 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `hang_and_climb_left` | Climbing | 2.1 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `hang_and_climb_rght` | Climbing | 2.1 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `hang_and_push_with_foot` | HangingfromLedge | 1.1 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `jump_and_hang_on_bar` | HangingfromLedge | 1.7 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `jump_down_from_wall` | HangingfromLedge | 1.3 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `jump_over_obstacle_1` | Jumping | 1.2 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `jump_over_obstacle_1_b` | Jumping | 1.2 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `jump_over_obstacle_2` | Jumping | 0.9 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `jump_over_obstacle_2_b` | Jumping | 0.9 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `jump_over_obstacle_b` | Jumping | 2.0 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `jump_to_catch_and_fall` | Acting | 4.2 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `ladder_climb_finish` | Climbing | 4.0 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `ladder_mount_start` | Climbing | 2.0 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `leap_right_and_catch` | Jumping | 2.7 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `parkour_vault` | VaultingOverObstacle | 2.7 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `parkour_vault_1` | VaultingOverObstacle | 1.2 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `parkour_vault_2` | VaultingOverObstacle | 1.2 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `parkour_vault_3` | VaultingOverObstacle | 2.3 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `parkour_vault_with_roll` | VaultingOverObstacle | 2.1 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `parkour_vault_with_roll_b` | VaultingOverObstacle | 2.1 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `prone_reach_help` | Transitioning | 18.4 |  | Erst mit Schleich- oder Deckungssystem (Nachtwache, Kundschafter) |
| `quad_climb_right` | HangingfromLedge | 1.7 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `quad_jump_left` | HangingfromLedge | 1.5 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `quad_jump_up` | HangingfromLedge | 1.7 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `roll_behind_cover` | VaultingOverObstacle | 3.5 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `rope_hang_idle` | HangingfromLedge | 2.6 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `run_and_leap` | Acting | 2.7 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `run_and_leap_b` | Acting | 2.7 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `sidelying_reach_help` | Transitioning | 14.7 |  | Erst mit Schleich- oder Deckungssystem (Nachtwache, Kundschafter) |
| `slow_bar_hang_left` | HangingfromLedge | 1.4 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `slow_bar_hang_right` | HangingfromLedge | 1.4 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `slow_ladder_climb` | Climbing | 3.0 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `stand_on_pole_and_balance` | Acting | 1.8 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `swing_on_rope_to_ground` | HangingfromLedge | 4.3 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `tightrope_walk` | Walking | 5.2 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `tightrope_walk_b` | Walking | 5.2 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `unarmed_vault` | VaultingOverObstacle | 0.8 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `upside_down_rope_hang` | HangingfromLedge | 2.4 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `upside_down_rope_hang_1` | HangingfromLedge | 2.7 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `upside_down_rope_hang_2` | HangingfromLedge | 1.5 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `vault_and_land` | VaultingOverObstacle | 3.0 |  | Erst mit Hindernis-, Sprung- oder Hangelsystem in der offenen Welt |
| `wall_support_jump_to_ground` | HangingfromLedge | 1.7 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |
| `wall_support_to_step_down` | HangingfromLedge | 0.9 |  | Erst mit Leiter-, Treppen- oder Klettersystem (Baustelle, Wehrgang) |

## ungeeignet (127)

| Clip | Gruppe | Sek. | Zielzustand | Beleg / Grund |
|---|---|---|---|---|
| `360_power_spin_jump` | Acting | 3.0 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `all_night_dance` | Dancing | 8.2 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `arm_circle_shuffle` | Dancing | 9.7 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `backflip` | PerformingStunt | 2.1 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `backflip_and_hooks` | Acting | 5.8 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `backflip_and_rise` | Acting | 2.7 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `backflip_b` | PerformingStunt | 2.1 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `backflip_jump` | Jumping | 4.1 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `backflip_sweep_kick` | PerformingStunt | 4.8 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `backflip_sweep_kick_b` | PerformingStunt | 4.8 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `baseball_pitching` | Acting | 4.0 |  | Modernes Fitnessgerät oder moderne Sportart |
| `bass_beats` | Dancing | 6.2 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `bicep_curl` | WorkingOut | 5.9 |  | Modernes Fitnessgerät oder moderne Sportart |
| `bicycle_crunch` | WorkingOut | 1.1 |  | Modernes Fitnessgerät oder moderne Sportart |
| `big_heart_gesture` | Acting | 6.2 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `boom_dance` | Dancing | 7.1 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `breakdance_1990` | Acting | 0.5 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `bubble_dance` | Dancing | 8.0 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `cardio_dance` | Dancing | 4.3 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `carry_heavy_cannon_forward` | Walking | 0.9 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `charged_ground_slam` | CastingSpell | 3.0 |  | Zauber- oder Fantasygeste ohne historische Entsprechung |
| `charged_spell_cast` | CastingSpell | 2.7 |  | Zauber- oder Fantasygeste ohne historische Entsprechung |
| `charged_spell_cast_1` | CastingSpell | 4.3 |  | Zauber- oder Fantasygeste ohne historische Entsprechung |
| `checkout_gesture` | Interacting | 6.5 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `cherish_pop_dance` | Dancing | 15.7 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `circle_crunch` | WorkingOut | 2.3 |  | Modernes Fitnessgerät oder moderne Sportart |
| `cowboy_quick_draw_shooting` | AttackingwithWeapon | 7.3 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `crouch_walk_left_with_gun` | CrouchWalking | 1.3 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `crystal_beads` | Dancing | 6.2 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `denim_pop_dance` | Dancing | 16.0 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `diagonal_wall_run` | Climbing | 2.0 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `dont_you_dare` | Dancing | 6.0 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `electrocuted_fall` | Dying | 6.3 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `electrocution_reaction` | GettingHit | 4.7 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `fast_lightning` | Dancing | 10.8 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `female_crouch_pick_gun_point_forward` | PickingUpItem | 2.4 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `flirty_strut` | Walking | 3.2 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `flying_fist_kick` | Punching | 4.7 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `forward_reload_subtle` | Transitioning | 3.7 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `forward_roll_and_fire` | AttackingwithWeapon | 3.3 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `frankenstein_walk` | Walking | 4.1 |  | Comic- oder Horrorfigur (Zombie, Mumie, Pinguin), stilfremd |
| `funky_walk` | Walking | 1.9 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `funny_dancing_1` | Dancing | 7.7 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `funny_dancing_2` | Dancing | 7.5 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `funny_dancing_3` | Dancing | 8.0 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `gangnam_groove` | Dancing | 10.1 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `gesture_with_hand_on_gun` | Interacting | 6.2 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `golf_drive` | WorkingOut | 3.1 |  | Modernes Fitnessgerät oder moderne Sportart |
| `groovy_walk` | Acting | 5.0 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `ground_flip_and_sweep_up` | Acting | 4.0 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `gun_hold_left_turn` | AttackingwithWeapon | 3.7 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `handbag_walk` | Acting | 3.7 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `handstand_flip` | Acting | 3.3 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `hip_hop_dance` | Dancing | 3.3 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `hip_hop_dance_1` | Dancing | 3.3 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `hip_hop_dance_2` | Dancing | 6.1 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `hip_hop_dance_3` | Dancing | 4.7 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `hip_hop_dance_b` | Dancing | 4.9 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `hot_walk` | Walking | 5.7 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `indoor_swing` | Dancing | 8.0 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `jazz_danc` | Dancing | 2.7 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `jazz_hands` | Acting | 2.7 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `jumping_head_scissor_takedown` | PerformingStunt | 3.7 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `kettlebell_swing` | WorkingOut | 5.8 |  | Modernes Fitnessgerät oder moderne Sportart |
| `kettlebell_swing_1` | WorkingOut | 5.8 |  | Modernes Fitnessgerät oder moderne Sportart |
| `kneeling_reload` | Transitioning | 6.9 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `leap_of_faith` | FallingFreely | 5.4 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `love_you_pop_dance` | Dancing | 10.0 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `mage_soell_cast` | CastingSpell | 2.3 |  | Zauber- oder Fantasygeste ohne historische Entsprechung |
| `mage_soell_cast_1` | CastingSpell | 3.5 |  | Zauber- oder Fantasygeste ohne historische Entsprechung |
| `mage_soell_cast_2` | CastingSpell | 3.0 |  | Zauber- oder Fantasygeste ohne historische Entsprechung |
| `mage_soell_cast_3` | CastingSpell | 3.3 |  | Zauber- oder Fantasygeste ohne historische Entsprechung |
| `mage_soell_cast_4` | CastingSpell | 2.2 |  | Zauber- oder Fantasygeste ohne historische Entsprechung |
| `mage_soell_cast_5` | CastingSpell | 11.4 |  | Zauber- oder Fantasygeste ohne historische Entsprechung |
| `mage_soell_cast_6` | CastingSpell | 2.3 |  | Zauber- oder Fantasygeste ohne historische Entsprechung |
| `mage_soell_cast_7` | CastingSpell | 2.7 |  | Zauber- oder Fantasygeste ohne historische Entsprechung |
| `mage_soell_cast_8` | CastingSpell | 1.3 |  | Zauber- oder Fantasygeste ohne historische Entsprechung |
| `magic_genie` | Dancing | 6.0 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `mummy_stagger` | Acting | 4.8 |  | Comic- oder Horrorfigur (Zombie, Mumie, Pinguin), stilfremd |
| `omg_groove` | Dancing | 13.5 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `one_arm_handstand` | PerformingStunt | 3.8 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `penguin_walk` | Acting | 2.0 |  | Comic- oder Horrorfigur (Zombie, Mumie, Pinguin), stilfremd |
| `phone_call_gesture` | Interacting | 10.0 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `phone_conversation` | Interacting | 4.8 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `pod_baby_groove` | Dancing | 13.3 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `pop_dance_lsa2` | Dancing | 11.0 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `prone_reload` | Transitioning | 6.4 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `red_carpet_walk` | Walking | 6.0 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `rifle_aim_turn_right` | TurningAround | 1.8 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `rifle_charge` | Running | 0.5 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `rifle_turn_left` | TurningAround | 1.5 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `rising_flying_kick` | Acting | 1.5 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `rope_hang_backflip_to_crouch` | HangingfromLedge | 1.9 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `run_and_shoot` | AttackingwithWeapon | 0.7 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `running_reload` | Transitioning | 3.7 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `shake_it_off_dance` | Dancing | 16.3 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `side_shot` | AttackingwithWeapon | 4.0 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `slow_orc_walk` | Walking | 5.5 |  | Comic- oder Horrorfigur (Zombie, Mumie, Pinguin), stilfremd |
| `slow_walk_reload` | Transitioning | 4.1 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `sprint_roll_and_flip` | Acting | 2.7 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `squat_stance` | Dancing | 4.7 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `stage_walk` | Walking | 6.7 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `standing_reload` | Transitioning | 3.3 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `step_hip_hop_dance` | Walking | 2.6 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `stylish_walk` | Walking | 3.5 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `stylish_walk_b` | Walking | 3.5 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `sumo_high_pull` | WorkingOut | 2.6 |  | Modernes Fitnessgerät oder moderne Sportart |
| `superlove_pop_dance` | Dancing | 8.5 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `texting_walk` | Walking | 2.0 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `thomas_flair_to_jump_up` | Acting | 2.5 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `unicycle_jump_dismount` | PerformingStunt | 2.8 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `vault_with_rifle` | VaultingOverObstacle | 0.8 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `walk_backward_while_shooting` | AttackingwithWeapon | 1.3 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `walk_backward_with_grenade` | Walking | 1.2 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `walk_backward_with_gun` | CrouchWalking | 1.0 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `walk_backward_with_gun_1` | Walking | 1.0 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `walk_forward_while_shooting` | AttackingwithWeapon | 3.3 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `walk_left_with_gun` | CrouchWalking | 1.2 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `walk_with_umbrella` | Walking | 1.3 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `walk_with_walker_support` | Walking | 3.7 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `walk_with_walker_support_b` | Walking | 3.7 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `walking_with_phone` | Walking | 2.5 |  | Modernes Requisit oder moderne Handlung, im Jahr 58 v. Chr. unpassend |
| `wall_flip` | PerformingStunt | 2.0 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `wall_push_jump_and_flip` | Acting | 2.0 |  | Akrobatik- oder Showstunt ohne passende Spielsituation |
| `ymca_dance` | Dancing | 4.5 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `you_groove` | Dancing | 13.5 |  | Moderner Popkultur-Tanz, im römischen Setting unpassend |
| `zombie_scream` | Acting | 2.8 |  | Comic- oder Horrorfigur (Zombie, Mumie, Pinguin), stilfremd |
