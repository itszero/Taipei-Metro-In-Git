# Taipei Metro in Git

[![Taipei Metro as a git graph](metro.svg)](metro.svg)

It's just a random idea and it looks like it has been previously published by [gugod](https://gugod.org/2009/12/git-graphing/), [othree](https://blog.othree.net/log/2016/09/17/git-mrt/) before.

This version took ideas from both versions and is fully automated. Each station is a commit with a tag associated for name lookup. Each line (segment) has its own branch for lookup.

To make it compatible with more git/visualization tools, the main branch is a multi-way merge with all branches and a special code/document commit.

NOTE: Git branches only marks a beginning of a line, however, Git branches does not have the capability to specify which direction to follow when it encounters a merge commit, therefore, visualization tools might visualize a branch with incorrect stations after the first multi-line station in the branch.

The techniques used in the script is somewhat useful if you're looking to create a monorepo. :p

See the graph with [Github](https://github.com/itszero/Taipei-Metro-In-Git/network) or [Sublime Merge](https://mobile.twitter.com/itszero/status/1260849067917144064).

# Update Data

This code reads from the metro route info from Taiwan's TDX transport open data platform. You can fetch a copy of data by going to the [TDX OpenAPI platform](https://tdx.transportdata.tw/api-service/swagger/basic/268fc230-2e04-471b-a728-a726167c1cfc#/Metro/MetroApi_Line_2091).

To fetch everything, get an API key and secret (Client ID and Client Secret) from your TDX account and run `ruby fetch.rb`. It asks for both, or reads them from `TDX_API_KEY` and `TDX_API_SECRET` if set.

To fetch the files by hand instead:

- Run the API (`/v2/Rail/Metro/StationOfLine/TRTC`), grab the curl command and save the output to `StationOfLine-TRTC.json`.
- Run the API (`/v2/Rail/Metro/Line/TRTC`), grab the curl command and save the output to `Line-TRTC.json`.

You can also grab data for TYMC, TRTCMG, NTMC and NTRT (which covers both the Danhai and Ankeng LRT). If they're found, they'll be processed too. My argument here is that while they're not necessarily operated by Taipei Metro, they are _connected_ to the core Taipei Metro.

# Run

Make sure you have `ruby`, `rsync` and `git` installed and run `ruby main.rb`

Run `ruby visualize.rb` to draw the result as a git graph in `metro.svg`. Each lane is a branch, with the oldest commit on the left. A vertical line joins a station shared by two lines. Where another one would close a loop, the station gets an arrow in the color of the other line instead.

# Updates

2026/12/30:
  - Added `fetch.rb` to download the data
  - Added NTMC and NTRT (NTRT replaces NTDLRT)
  - Stations spelled differently by each operator are now merged
  - Branch stations (such as 小碧潭 and 新北投) now connect to the right station

2023/02/11:
  - Including TYMC, NTDLRT, TRTCMG
  - Added english names
  - Switched to the new format with the new TDX platform
  - I was going to add Ankang LRT data but it is not available on the source yet
  - Unfortunately there are some station names inconsistentcies so some stations are not properly merged while on different line (such as 三重 (TRTC) is 三重站 on TYMC)

2020/10/04:
  - Updated data for Y line (環狀線, Circular Line)

# License

Copyright 2020 Zero Cho

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
