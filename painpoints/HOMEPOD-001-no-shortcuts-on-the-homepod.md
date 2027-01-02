# HOMEPOD-001: The HomePod Can't Run Your Shortcuts

**Device:** HomePod mini (HomePodOS)
**Intent:** Say "Hey Siri, [my shortcut]" and have the HomePod run it, with no iPhone in the house
**Severity:** Architectural gap: the one Apple device that is only voice has no voice automation of its own
**Status:** Open. Workaround built, see the end
**Filed:** 2027-01-02

---

## The Friction

Three ordinary requests, one HomePod mini, one evening:

| Asked | Wanted | Got |
|---|---|---|
| "What's the temperature?" | The room, from the sensor inside the HomePod | The weather outside |
| "What's the population of the Earth?" | About eight billion | No answer |
| A shortcut, by name | The shortcut runs | It only can if an iPhone or iPad is on the same Wi-Fi |

Apple calls the last one [Personal Requests](https://support.apple.com/HT208322): the HomePod hears you, and your iPhone or
iPad does the work. Take the phone out, or keep its Wi-Fi off, and your shortcuts are gone. A Mac on the same network,
awake and able to run the same shortcut, is not asked.

## What exists today

| Kind | Runs on | Started by | Can you ask it something? |
|---|---|---|---|
| Your shortcuts | iPhone or iPad | "Hey Siri, [name]" | Yes |
| Home automations ("Convert to Shortcut") | The [home hub](https://support.apple.com/guide/shortcuts/apd2a290f633/ios), which can be a HomePod | A time, a sensor, an accessory | No |

So a home hub already runs a form of Shortcuts. What is missing is the door from your voice to your own shortcuts.

It isn't a matter of a small chip. Hard questions don't have to be answered on the HomePod: Apple's Private Cloud Compute
answered "What is the population of the Earth?" in 3 seconds when asked from a Mac mini on 2027-01-01. Apple has also
[announced Siri AI for supported HomePod mini speakers](https://www.apple.com/newsroom/2026/10/apple-announces-the-next-generation-of-homepod-mini/).
That should help with questions. It is not the same as running *your* shortcuts.

## What HomePodOS should have

1. **Run shortcuts on the HomePod.** Anything that needs only the network, the home, sound and the sensors.
2. **Hand over to any of my devices.** If a shortcut needs more, use the Mac or Apple TV that is awake, not only a phone.
3. **One sentence, with the question in it.** "Ask Brainbox how tall Everest is", not a name, a pause, then a question.
4. **The model as an action.** Use Model, with Private Cloud Compute, in a shortcut that runs on the HomePod.
5. **The room comes first.** A device with a thermometer in it should answer "what's the temperature" with the room, or
   say both.
6. **The sensors as triggers and values in any shortcut,** not only in Home automations.
7. **A quiet way to run and test.** Run a shortcut from a Mac or phone with the answer as text, no sound. A HomePod lives
   in a shared room. When someone is reading and a child is playing, you can't build for it out loud.
8. **Household manners.** Quiet hours, a low voice, and a say in who may start what.
9. **A log.** What it heard, what it ran, what failed. Today, when a shortcut doesn't run, Siri just answers something else.

## What Sal Would Say

> "The power of the computer should reside in the hands of the one using it."

On a HomePod the person has no hands on it at all, only a voice. That makes it the device where automation matters most,
and it is the one where Apple offers the least.

## The workaround: a Mac that poses as a light switch

`bin/homepod-switches` makes a Mac look like a smart home switch. "Hey Siri, turn on Room Report" → the switch turns on →
the Mac runs the script or shortcut → the HomePod speaks the result over AirPlay. After setup, no iPhone is needed.

It is quiet by default and can be tested with no sound, which is point 7 above.

**What it can't do:** take a question, since Siri only passes on or off. It also needs a Mac awake on the same network.
That anyone has to disguise a computer as a light switch to run a shortcut is the whole painpoint in one picture.

## Related

- [HOME-001: no AppleScript or command line for HomeKit](HOME-001-no-applescript-homekit-cli.md)
- [PLATFORM-001: automation fragmentation](PLATFORM-001-automation-fragmentation.md)
- [HomePod device page](../wiki/devices/HomePod.md) · [card](../features/homepod-switches.feature)
