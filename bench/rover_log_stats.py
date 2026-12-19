"""Summarize a whole agent session from a llama-server log: one Markdown table row per log.

It sums the per-request `print_timing` lines that llama-server writes (any build since late 2026):
prompt tokens actually read (cache hits are not counted), generated tokens, average read and generation
speed, the share of accepted speculative (MTP / n-gram) draft tokens, the number of requests and of
error lines (` E `). "Time" runs from the first request to the last answer.

usage: python rover_log_stats.py <name>=<server.log> [<name>=<server.log> ...]
       (run llama-server with output to a file, e.g.  llama-server ... 2> server.log)
"""
import re, sys

PE = re.compile(r"^(?:\[\d+\] )?(\S+) I slot print_timing: .*task (\d+) \| prompt eval time =\s*([\d.]+) ms /\s*(\d+) tokens")
EV = re.compile(r"task (\d+) \|\s+eval time =\s*([\d.]+) ms /\s*(\d+) tokens")
DR = re.compile(r"task (\d+) \| draft acceptance = [\d.]+ \(\s*(\d+) accepted /\s*(\d+) generated\)")
LAUNCH = re.compile(r"^(?:\[\d+\] )?(\S+) I slot\s+launch_slot_")
ERR = re.compile(r"^(?:\[\d+\] )?\S+ E ")


def uptime(s):  # llama-server log time "m.ss.mmm.uuu" -> seconds
    m, s_, ms, us = s.split(".")
    return int(m) * 60 + int(s_) + int(ms) / 1e3 + int(us) / 1e6


def stats(log):
    pt = pn = et = en = acc = gen = nreq = nerr = 0
    first = last = None
    for line in open(log, encoding="utf-8", errors="replace"):
        line = line.rstrip("\n")
        if (m := LAUNCH.match(line)) and first is None:
            first = uptime(m.group(1))
        if m := PE.match(line):
            nreq += 1; pt += float(m.group(3)); pn += int(m.group(4)); last = uptime(m.group(1))
        if m := EV.search(line):
            et += float(m.group(2)); en += int(m.group(3))
        if m := DR.search(line):
            acc += int(m.group(2)); gen += int(m.group(3))
        if ERR.match(line):
            nerr += 1
    return dict(wall=(last - first) if first is not None and last else 0, model=(pt + et) / 1000, pn=pn, en=en,
                pps=pn / (pt / 1000) if pt else 0, gps=en / (et / 1000) if et else 0,
                draft=100 * acc / gen if gen else 0, nreq=nreq, nerr=nerr)


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    print("| run | time (first request to last answer) | model busy | prompt tokens read | tokens generated | read t/s | gen t/s | drafts accepted | requests | error lines |")
    print("|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|")
    for a in sys.argv[1:]:
        name, log = a.split("=", 1)
        s = stats(log)
        print(f"| {name} | {s['wall'] / 60:.1f} min | {s['model'] / 60:.1f} min | {s['pn']:,} | {s['en']:,} | {s['pps']:.0f} | "
              f"{s['gps']:.1f} | {s['draft']:.0f}% | {s['nreq']} | {s['nerr']} |")


if __name__ == "__main__":
    main()
