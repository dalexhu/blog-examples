"""A small model of weekly releases: what happens when work takes longer than estimated?

Assumptions, all of them easy to change: 5 developers with 4 coding days per iteration, stories
estimated at 1 to 3 days, the real time is the estimate times a random factor (median 1.0, now
and then double). The numbers describe this model, not any team.
"""
import math
import random
from statistics import mean

DEVELOPERS, CODING_DAYS, WEEKS, RUNS = 5, 4, 26, 200


def story(rng):
    estimate = rng.choice((1, 1, 2, 2, 3))
    return {"estimate": estimate, "left": estimate * rng.lognormvariate(0, 0.4)}


def fill(rng, queue, days):
    """Top the queue up to the planned number of days; the next story must still fit."""
    while True:
        new = story(rng)
        if sum(s["estimate"] for s in queue) + new["estimate"] > days:
            return queue
        queue.append(new)


def wait_for_everything(rng, load):
    day, releases, done = 0, 0, 0
    while True:
        queues = [fill(rng, [], CODING_DAYS * load) for _ in range(DEVELOPERS)]
        slowest = max(sum(s["left"] for s in q) for q in queues)
        day += 5 + max(0, math.ceil(slowest - CODING_DAYS))
        if day > WEEKS * 5:
            return releases, done
        releases, done = releases + 1, done + sum(map(len, queues))


def leave_on_time(rng, load):
    done, queues = 0, [[] for _ in range(DEVELOPERS)]
    for _ in range(WEEKS):
        for queue in queues:
            fill(rng, queue, CODING_DAYS * load)
            time = CODING_DAYS
            while queue and time > 0:
                spent = min(time, queue[0]["left"])
                queue[0]["left"] -= spent
                time -= spent
                if queue[0]["left"] <= 1e-9:
                    queue.pop(0)
                    done += 1
    return WEEKS, done


def main():
    print(f"== {WEEKS} weeks, {RUNS} runs, averages")
    for name, policy in (("wait until everything is done", wait_for_everything), ("leave on time, carry the rest", leave_on_time)):
        for load in (1.0, 0.75):
            results = [policy(random.Random(seed), load) for seed in range(RUNS)]
            print(f"   {name}, planned {load:4.0%}: {mean(r for r, _ in results):4.1f} releases, "
                  f"{mean(d for _, d in results):5.1f} stories")


if __name__ == "__main__":
    main()
