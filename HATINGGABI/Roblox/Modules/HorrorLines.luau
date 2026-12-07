-- HATINGGABI - all story text (ReplicatedStorage.Modules.HorrorLines)
-- Filipino first, English in brackets for subtitles. {NAME} is replaced with the player's display name.
local Lines = {}

Lines.Radio = {
	"...magandang madaling-araw sa ating mga tagapakinig sa probinsya... [good early morning to our listeners in the province]",
	"...isang paalala: iwasang bumiyahe sa Km 47 pagkalipas ng hatinggabi... [a reminder: avoid travelling at Km 47 after midnight]",
	"...may nag-text: 'may nakatayo sa tabi ng niyogan, hindi gumagalaw'... [a listener texted: 'someone is standing by the coconut trees, not moving']",
	"...hinahanap pa rin si Maria Santos, labing-siyam na taong gulang... [Maria Santos, 19, is still missing]",
	"...ang susunod na kanta ay para sa lahat ng gising pa... [the next song is for everyone still awake]",
}

Lines.RadioName = {
	"...{NAME}... {NAME}... naririnig mo ba ako? [can you hear me?]",
	"...{NAME}, huwag mong buksan ang pinto... [don't open the door]",
	"...{NAME}... nasa likod mo ako. [I'm behind you.]",
}

Lines.Inspect = {
	Pump = {
		"Bomba 1. Diesel. Malinis ang counter. [Pump 1. Diesel. Counter is clean.]",
		"Bomba 2. Unleaded. Basa pa ang nozzle... wala namang nagpakarga. [Pump 2. The nozzle is still wet... nobody refuelled.]",
		"Bomba 3. Premium. Ang display ay nagpapakita ng 04:44 litro. [Pump 3. The display shows 04.44 litres.]",
	},
	Tricycle = "Walang drayber. Mainit pa ang makina. [No driver. The engine is still warm.]",
	TricycleOn = "Nakabukas ang ilaw. Walang tao. [The headlights are on. Nobody's here.]",
	Newspaper = "BABAE, NAWAWALA SA KM 47. 'Huling nakita sa gasolinahan.' [WOMAN MISSING AT KM 47. 'Last seen at the gas station.']",
	WarningSign = "HUWAG LUMABAS PAGKATAPOS NG 12. [Don't go outside after 12.]",
	SantoNino = "Ang Santo Niño. May bagong kandila... sino ang nagsindi? [Fresh candles... who lit them?]",
	SantoNinoTurned = "...hindi ba nakaharap ito sa pinto kanina? [...wasn't it facing the door before?]",
	Altar = "Isang maliit na dambana. Para sa namatay dito sa daan. [A small roadside shrine, for someone who died on this road.]",
	Mirror = "Basag ang salamin. Parang may gumalaw sa likod ko. [The mirror is cracked. Something moved behind me.]",
	MissingPoster = "NAWAWALA: Maria L. Santos, 19. Huling nakita: Km 47, 2:30 ng madaling-araw. [MISSING. Last seen Km 47, 2:30 AM.]",
}

Lines.Customer = {
	Greeting = "Bukas pa ba kayo? [Are you still open?]",
	Choices = { "Opo, bukas pa. [Yes, still open.]", "Sarado na po. [We're closed.]" },
	AfterOpen = "Pabili... ng kandila. Para sa anak ko. [I'd like... a candle. For my child.]",
	AfterClosed = "...pero nakabukas ang ilaw mo. [...but your lights are on.]",
}

Lines.Thoughts = {
	Start = "Alas-dos y medya. Ako na lang ulit mag-isa sa night shift. [2:30 AM. Alone on the night shift again.]",
	Restroom = "May kumakatok... mula sa loob ng CR. [Someone is knocking... from inside the restroom.]",
	RestroomEmpty = "...walang tao. [...nobody's in there.]",
	CCTVMissing = "Nasa camera dapat siya... pero wala. [She should be on camera... but she isn't.]",
	Footsteps = "...may sumusunod ba sa akin? [...is someone following me?]",
	LookedAway = "Nandoon lang siya kanina. [They were right there a second ago.]",
}

Lines.Tasks = {
	{ id = "pumps", text = "Suriin ang tatlong bomba [Check the 3 pumps]", count = 3 },
	{ id = "cctv", text = "Tingnan ang CCTV [Check the CCTV]", count = 1 },
	{ id = "restroom", text = "Silipin ang CR [Check the restroom]", count = 1 },
	{ id = "radio", text = "Buksan ang radyo [Turn on the radio]", count = 1 },
	{ id = "survive", text = "Hintayin ang umaga [Wait for morning]", count = 1 },
}

Lines.TV = { "HUWAG KANG LILINGON", "NAKIKITA KITA", "KM 47", "BAKIT KA PA GISING" }

return Lines
