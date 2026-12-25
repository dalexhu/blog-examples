"""A small model of weekly releases: what happens when work takes longer than estimated?

Assumptions, all of them easy to change:

- 5 developers with 4 coding days per iteration, each with an own row of stories;
- stories are estimated at 1 to 3 days; the real time is the estimate times a random factor
  (median 1.0, now and then double);
- the plan is a limit: stories are taken in order until the next one does not fit. That one
  waits for the next iteration, so the plan is usually not quite full;
- a story carried over still counts with its whole estimate in the next plan;
- "leave on time" always leaves on time. Its number of releases is an assumption, not a result.

Both policies get the same stories. The numbers describe this model, not any team.
"""
import math
import random
from statistics import mean

DEVELOPERS, CODING_DAYS, WEEKS, RUNS = 5, 4, 26, 200


class Stories:
    """The row of stories of one developer. The same seed gives the same row."""

    def __init__(self, seed):
        self.rng, self.next = random.Random(seed), None

    def fill(self, queue, days):
        while True:
            if self.next is None:
                estimate = self.rng.choice((1, 1, 2, 2, 3))
                self.next = {"estimate": estimate, "left": estimate * self.rng.lognormvariate(0, 0.4)}
            if sum(s["estimate"] for s in queue) + self.next["estimate"] > days:
                return queue
            queue.append(self.next)
            self.next = None


def wait_for_everything(rows, load):
    day, releases, done = 0, 0, []
    while True:
        queues = [row.fill([], CODING_DAYS * load) for row in rows]
        slowest = max(sum(s["left"] for s in q) for q in queues)
        day += 5 + max(0, math.ceil(slowest - CODING_DAYS))
        if day > WEEKS * 5:
            return releases, done
        releases += 1
        done += [s["estimate"] for q in queues for s in q]


def leave_on_time(rows, load):
    done, queues = [], [[] for _ in rows]
    for _ in range(WEEKS):
        for row, queue in zip(rows, queues):
            row.fill(queue, CODING_DAYS * load)
            time = CODING_DAYS
            while queue and time > 0:
                spent = min(time, queue[0]["left"])
                queue[0]["left"] -= spent
                time -= spent
                if queue[0]["left"] <= 1e-9:
                    done.append(queue.pop(0)["estimate"])
    return WEEKS, done


def main():
    print(f"== {WEEKS} weeks, {RUNS} runs, averages")
    for name, policy in (("wait until everything is done", wait_for_everything), ("leave on time, carry the rest", leave_on_time)):
        for load in (1.0, 0.75):
            results = [policy([Stories(f"{run}-{d}") for d in range(DEVELOPERS)], load) for run in range(RUNS)]
            print(f"   {name}, plan up to {load:4.0%}: {mean(r for r, _ in results):4.1f} releases, "
                  f"{mean(len(d) for _, d in results):5.1f} stories, {mean(sum(d) for _, d in results):5.1f} estimated days")


if __name__ == "__main__":
    main()
