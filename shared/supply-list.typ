// The two-week supply list. Each block is one section of the list: its heading (== Food), then one
// line per item. Words in _italics_ at the end of a line say how long the item keeps. A bare length
// of time reads as how much to have ("soup, 2 to 5 years"), so each one starts with what it is:
// _keeps for 2 to 5 years_. "keeps for" is a label, the same after one item or several: a bare
// "keep" on a line of its own reads as an instruction.
// To add an item, add a line. The sheets are laid out in pages/supply-*.typ, which name these blocks.

#let water = [
== Water
- Drinking water: 1 to 2 gallons a person a day, for two weeks _store-bought: date on the bottle; home-filled keeps for 6 months_
- Food-grade jugs or containers to fill
- Plain unscented bleach, a filter or tablets to treat water _bleach keeps for 1 year_
- Buckets for hauling and flushing
- A thermos, to fill with hot water before a storm
]

#let food = [
== Food
- Canned meat, fish, beans, vegetables and soup _keeps for 2 to 5 years_
- Canned fruit and tomatoes _keeps for 12 to 18 months_
- Pasta and white rice _keeps for about 2 years_
- Dried beans, oatmeal, cereal _keeps for about 1 year_
- Peanut butter, nuts, crackers _keeps for 6 to 12 months_
- Energy bars, dried fruit, jerky _date on the pack_
- Shelf-stable or powdered milk _date on the pack_
- Home-canned food _keeps for 1 year_
- Freeze-dried emergency meals, if rotating food is a chore _sold with a 25-year shelf life; they need water_
- Baby food and formula, special diets _use-by date_
- Pet food _date on the bag_
- Coffee, tea, salt, sugar, oil, spices, treats
- Manual can opener, paper plates and cups
]

#let fuel = [
== Fuel and generator
- Gasoline in approved cans, kept outside the house _goes stale in 3 to 6 months; about a year with stabilizer_
- Fuel stabilizer
- Propane cylinders, full, stored outdoors and away from the house _does not go stale_
- Generator oil, air filter, spark plug
- Camp stove or grill and its fuel, for outdoors only
]

#let medicine = [
== Medicine and first aid
- Prescription medicines: an extra supply _date on the label; use the oldest first_
- A written list of medicines, doses and doctors, and copies of prescriptions
- Pain and fever reducer, allergy medicine, antacid, anti-diarrheal _date on the label_
- Stop the Bleed kit _check dates each fall_
- Nitrile gloves, gauze pads and rolls, bandages, tape _sterile gauze keeps for 3 to 5 years_
- Elastic wraps, a moldable splint, a blister kit
- Instant cold packs, reusable heat packs _date on the pack_
- Tweezers, shears, thermometer, emergency blankets
- Spare glasses, hearing-aid batteries
]

#let kids = [
== Kids and comfort
- Games, books, puzzles, comfort items
]

#let hygiene = [
== Hygiene
- Toilet paper, moist wipes, hand sanitizer _check the sanitizer’s date_
- Personal and feminine hygiene supplies
- Diapers and wipes, if you need them
- Heavy trash bags, and cat litter or sawdust for a bucket toilet
]

#let papers = [
== Documents and cash
- Cash in small bills, \$200 or more
- IDs, Social Security cards, birth certificates, passports, insurance and bank papers and family photos, in a waterproof container you can carry
]

#let pets = [
== Pets and animals
- Water and bowls
- Leash, crate and a photo of each
- Waste bags or litter, and something familiar
- Extra feed for livestock
]

#let light = [
== Light and power
- Flashlights, headlamps, solar lights: one for each person
- Extra AA, AAA, D and 9-volt batteries _keeps for up to 10 years; go by the date on the pack_
- Battery or hand-crank radio
- Power bank and phone cords _top up every few months_
- Candles in safe holders, lighters, matches in a waterproof box
- Heavy outdoor extension cords, where everyone can find them
]

#let warmth = [
== Warmth and winter
- A wool blanket or sleeping bag for each person
- Long layers, hats, sturdy boots
- Chemical handwarmers _date on the pack_
- Plastic sheeting, bubble wrap, duct tape and zip ties to seal off rooms
- Snow shovel, roof rake, snowshoes, sand and salt
]

#let tools = [
== Tools and safety
- A 5-gallon bucket with a screw-on lid, for the outage kit
- Fire extinguisher _check the gauge; date on the label_
- Smoke alarms _last 10 years from the date on the back_
- CO alarms _last 5 to 7 years_
- Refrigerator and freezer thermometers
- Wrench or pliers to shut off utilities
- Work gloves, dust masks, tarp, rope
- Whistle, paper, pencils, a marker for dating supplies
]

#let vehicle = [
== Vehicle
- Emergency kit in the car: jump pack, small shovel, cat litter, gloves
]
