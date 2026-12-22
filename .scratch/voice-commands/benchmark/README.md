# Voice command benchmark

How often the app does the right thing when people ask in their own words. Latest numbers: [results.md](results.md).

```bash
python3 .scratch/voice-commands/benchmark/bench.py            # print the results
python3 .scratch/voice-commands/benchmark/bench.py failures   # and every failed clean sentence
```

It needs only Xcode and Python. No phone, audio or models. It takes 1 to 2 minutes (110 seconds on a busy Mac, after the build), and waits first if another build is running.

## Run it on another branch

The script tests the app code of the checkout it is in, so copy this folder there:

```bash
git checkout <branch-with-the-benchmark> -- .scratch/voice-commands/benchmark   # in the other branch's folder
python3 .scratch/voice-commands/benchmark/bench.py
```

Compare only runs with the same `sentences.txt` and `mistakes.json`. The first line of the output names the commit.

## What it measures

- **Sentences:** `sentences.txt`, written before the first run, without copying the catalogue. The writer had read the catalogue to learn what each command does. **No native speaker has checked them.** There are fewer for Southern and Hawrami, where the writer was least sure: treat those two as rough.
- **Decision:** `main.swift` follows the app's own order: clean the text, repair times, find the command, then calls, reminders and fixed answers. It never acts. It assumes no question is open.
- **Misheard sentences:** each sentence three times, with letters changed the way the speech models really changed them (`mistakes.json`: 733 clips already scored in this repo). Each copy gets as many mistakes as one real clip of that dialect. The random seed is fixed.
- **Ordinary speech:** real transcripts already in the repo. "Clean" is the correct text, "misheard" is what the model really wrote. Whole sentences (long stories are cut into 25 words), and pieces of 2 to 5 words, which are as short as a command and so harder.
- **Right:** the asked command ran. Two older answers also count: prayer times for "when is the next prayer", and a reminder for "tell me in 10 minutes". This was decided before the first run.

## What it can't tell you

- These are written sentences with real kinds of model mistakes, not recordings of people. Whole misheard or missing words are left out, and so are clips with more than 40% wrong letters, so real speech will be harder.
- **Badini** has no scored model output in Arabic letters. Those sentences borrow Sorani's mistakes. The app uses the Kurmanji model for Badini, which writes Latin letters, so Badini is also tested in Latin letters with Kurmanji's mistakes.
- The matcher's letter costs and limits were tuned on some of the same clips. The mistakes here come only from clips its costs were not learned from, but some of the ordinary sentences were used to tune its limits.
- Times are from the Mac, not the iPhone.

## Add a command

Add `[commandID]` and its sentences to `sentences.txt`. The script says which commands have none. Write them before looking at the new words in the catalogue, and **never copy them into the catalogue**: then the benchmark only measures its own answers. Don't change a sentence because it fails. The other sentences keep the same mistakes.

`bench.py learn <folder>` counts the letter mistakes again. It needs a checkout with the git-ignored `.scratch/public-test/fleurs-test-live-ft-160.json`.
