#import "/typst/kit.typ": *

= Our household
#subtitle[Who lives here, how to find us, and where we stand]

#row[911 address #blank]
#row[How to find us, if you have never been here #blank]
#row[#blank]
#row[Who lives here #blank cell #blank-long]
#row[#blank cell #blank-long]
#row[#blank cell #blank-long]
#row[#blank cell #blank-long]
#row[#blank cell #blank-long]
#row[If we can’t get home, we meet at #blank]
#row[Out-of-state contact #blank phone #blank-long]

== Could we go two weeks?
#note[Fill this in last. Any short line is the next thing to work on.]
#form-table(
  columns: (1fr, 1.02in, 1.02in, .42in),
  header: ([What], [Two weeks takes], [We have], centred[Page]),
  [Drinking water], unit[gallons], unit[gallons], pageno(pg("water")),
  [Food], unit[meals], unit[days], pageno(pg("food")),
  [Generator fuel], unit[gallons], unit[gallons], pageno(pg("gen3")),
  [Heating fuel or wood], fixed[14 days], unit[days], pageno(pg("heat")),
  [Medicines], fixed[14 days], unit[days], pageno(pg("people")),
  [Feed and water for animals], fixed[14 days], unit[days], pageno(pg("animals")),
)

== What’s inside
#contents
