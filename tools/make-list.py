#!/usr/bin/env python3
"""Writes app/achievements.json. Edit the table here, then run it.

Columns: name | points | secret | kind | how to get it
The order is the order players' lists use, and the game's Xbox numbers follow it: the second row is
1, the third 2, and so on. Seen from the game on 2026-12-14, 15 of them: 1, 2, 13, 14, 15, 19, 27,
31, 34, 41, 42, 45, 47, 52 and 54. Every one reported as partly done was one that counts up
to something. The other numbers follow from the order. The first row, for having all
the rest, has no number known: the tracker gives that one itself ("rest").
"""
import json, pathlib, re

TABLE = """
Vice Got a Price!|0||gold|Unlock every other achievement.
Just Like Paradise|5|s|story|Finish the mission Gone Fishing.
Paradise Lost|20|s|story|Finish chapter 1.
T**s Ass Drug Money|20|s|story|Finish chapter 2.
Vice City, Baby!|20|s|story|Finish chapter 3.
Top Of The World, Ma|20|s|story|Finish chapter 4.
You Gotta Know When to Get Off|50|s|story|Finish the last mission.
Trust|10|s|story|Finish the mission Breakfast Run.
Break the Bank|25|s|story|Finish the mission The Cartel Heist.
Family Matters|15|s|story|Finish the mission Child's Play.
DWNFALL|15|s|story|Finish the mission Headliners.
Hi-Jacked|25|s|story|Finish the mission VCIA Takedown.
Snow Storm|25|s|story|Finish the mission Operation Savage Glory.
A Long Road|100||gold|Reach 100% completion.
Cunning Stunts|40||play|Complete 250 stunts.
Master of None|20||play|Try every kind of activity once.
The Shootist|40||play|Get gold in every shooting range challenge.
Top Fun|15||play|Win a drone race at every location.
Earn Cash, Not Kudos|20||play|Win 20 different races.
Baited My Tackle|10||play|Beat Cal in a fishing challenge.
Stick Fiddler|10||play|Finish an arcade game.
Road to Rehabilitation|15|s|people|Finish Andy's last mission.
This Was No Boat Accident|15|s|people|Finish Kenton's last mission.
The Lone Rider|15|s|people|Finish Billy's last mission.
Strangers & Freaks|30||people|Finish 8 strangers' mission strands.
Supply & Demand|20|s|people|Finish Randy's last mission.
Spin On This!|15|s|people|Finish Tyrone's last mission.
Positive Mental Attitude|10||explore|Meditate at every spot in Leonida.
Fair Game|15|s|people|Hunt a unique animal for Bret.
Don't Touch My Deck|30||explore|Complete 3 sets of collectible cards.
You WAiNKer!|30||explore|WAiNK at 100 locations.
One Last Thing|5||play|Complete 50 challenges.
Hot Together|20||crime|With your partner, escape a 4-star wanted level.
Retail Therapy|20||crime|With your partner, rob 3 shops in a row without losing your wanted level.
Whip It Good|20||explore|Discover 100 vehicles.
Gunslinger|10||crime|Take down 5 enemies in one use of Combat Focus.
Catch Me If You Can|10|s|crime|Take a passenger jet from the gate at VCIA.
Challenging Tank|10|s|crime|Get into a military tank.
Sneakthief|10||crime|Rob a jewelry store without being detected.
Maximum Withdrawal|40||crime|Rob 5 bank vaults and get away.
A Classic Blitz Play|10||crime|Rob an armored truck and get away.
The Goodtime State|20||explore|Explore all of Leonida.
Pest Control|20||crime|Rob an illegal operation of every gang.
In The Beginning...|5|s|explore|Have a cocktail with a view on Ocean Beach.
Capital Offense|5|s|crime|Smash a vehicle out of a showroom.
Let's Go Bowling|5|s|crime|Do the job at the Kolt & Associates bowling alley.
Personal Best|5|s|play|Train with your partner until both have full Strength.
Actions Speak Louder|5|s|play|Make 500 choices that shape your Criminal Profile.
Bad Luck, I Guess|5|s|play|Get a second chance at something. How exactly isn't known yet.
The Truth Is Out There|5|s|explore|Get abducted by a UFO.
Ten Pin|5|s|crime|Knock enemies over with a melee hit from a moving vehicle.
Dime on the Dollar|20||money|Earn $250,000 by laundering marked bills through contacts.
Treat Yo Self|15||money|Spend $100,000 across all shops.
Little Boxes|15||money|Buy every garage.
On the Spot|15||money|Register 10 vehicles in the Scooter Bros app.
"""

out = []
for number, line in enumerate(TABLE.strip().splitlines()):
    name, score, secret, kind, how = line.split("|")
    out.append({
        "slug": re.sub(r"[^a-z0-9]+", "-", name.lower().replace("'", "")).strip("-"),
        "name": name, "score": int(score), "secret": secret == "s", "kind": kind, "how": how,
        "id": number or None, **({} if number else {"rest": True}),
    })
assert len(out) == 55 and len({a["slug"] for a in out}) == 55
assert sum(a["score"] for a in out) == 1000, sum(a["score"] for a in out)
assert sum(a["secret"] for a in out) == 28, sum(a["secret"] for a in out)
path = pathlib.Path(__file__).resolve().parent.parent / "app" / "achievements.json"
path.write_text(json.dumps(out, indent=1, ensure_ascii=False) + "\n")
print(f"{path}: {len(out)} achievements")
