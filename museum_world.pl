/* ============================================================
   [M1] WORLD, MAP AND STATIC KNOWLEDGE
   Owner: Member 1

   This file contains only static knowledge about the game
   world. It never asserts or retracts dynamic game facts.

   Door model:
   - Archive has two real entrances: Security Office (west) and
     East Gallery (south).
   - Both entrances are controlled by the single fact
     door_state(archive_door, State), which is owned by Member 2.
   - The pair of gated_link/2 facts marks which room transitions
     require the archive door to be open.
   ============================================================ */

/* Rooms ------------------------------------------------------- */

room(atrium).
room(west_gallery).
room(east_gallery).
room(restoration_lab).
room(security_office).
room(archive).
room(loading_bay).

room_label(atrium, 'Atrium').
room_label(west_gallery, 'West Gallery').
room_label(east_gallery, 'East Gallery').
room_label(restoration_lab, 'Restoration Lab').
room_label(security_office, 'Security Office').
room_label(archive, 'Archive').
room_label(loading_bay, 'Loading Bay').

/* Directions --------------------------------------------------- */

direction(n).
direction(s).
direction(e).
direction(w).

direction_name(n, north).
direction_name(s, south).
direction_name(e, east).
direction_name(w, west).

opposite(n, s).
opposite(s, n).
opposite(e, w).
opposite(w, e).

/* Room graph ---------------------------------------------------
   Every playable edge is declared in both directions so the
   map is symmetric.

   Top row:      Restoration Lab -- Security Office -- Archive
   Middle row:   West Gallery ----- Atrium ----- East Gallery
   Bottom row:                           Loading Bay

   Archive also connects to East Gallery (its south entrance).
   =----------------------------------------------------------- */

path(atrium, n, security_office).
path(security_office, s, atrium).

path(atrium, w, west_gallery).
path(west_gallery, e, atrium).

path(atrium, e, east_gallery).
path(east_gallery, w, atrium).

path(east_gallery, s, loading_bay).
path(loading_bay, n, east_gallery).

path(east_gallery, n, archive).
path(archive, s, east_gallery).

path(west_gallery, n, restoration_lab).
path(restoration_lab, s, west_gallery).

path(restoration_lab, e, security_office).
path(security_office, w, restoration_lab).

path(security_office, e, archive).
path(archive, w, security_office).

/* Archive doors ------------------------------------------------ */

gated_link(security_office, archive).
gated_link(archive, security_office).
gated_link(east_gallery, archive).
gated_link(archive, east_gallery).

/* Room descriptions --------------------------------------------- */

describe_room(Room) :-
    findall(Sentence, room_sentence(Room, Sentence), Sentences),
    write_sentences(Sentences),
    !.

describe_room(Room) :-
    format('You are in the ~w.~n', [Room]).

write_sentences([]).
write_sentences([Sentence|Rest]) :-
    write(Sentence),
    nl,
    write_sentences(Rest).

room_sentence(atrium,
    'You are in the Atrium, the central hall of the museum.').
room_sentence(atrium,
    'Exits lead to the Security Office, the West Gallery and the East Gallery.').

room_sentence(west_gallery,
    'You are in the West Gallery.').
room_sentence(west_gallery,
    'The display case for the Aurora Mask stands in the middle of the room.').

room_sentence(east_gallery,
    'You are in the East Gallery.').
room_sentence(east_gallery,
    'It connects the Atrium with the Loading Bay and has a staircase up to the Archive.').

room_sentence(restoration_lab,
    'You are in the Restoration Lab.').
room_sentence(restoration_lab,
    'Conservation tools and equipment are stored here.').

room_sentence(security_office,
    'You are in the Security Office.').
room_sentence(security_office,
    'The ARGUS console and the access card reader are mounted on the wall.').

room_sentence(archive,
    'You are in the Archive, the climate-controlled storage vault.').
room_sentence(archive,
    'It holds the museum''s most sensitive objects.').

room_sentence(loading_bay,
    'You are in the Loading Bay.').
room_sentence(loading_bay,
    'The external dock door is sealed by the lockdown.').

/* Helper queries ------------------------------------------------ */

exits(Room, Exits) :-
    findall(Dir, path(Room, Dir, _), Dirs),
    sort(Dirs, Exits).

adjacent(RoomA, RoomB) :-
    path(RoomA, _, RoomB).

adjacent(RoomA, RoomB) :-
    path(RoomB, _, RoomA).
