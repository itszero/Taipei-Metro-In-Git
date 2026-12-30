#!/usr/bin/env ruby
# Draws the commit graph made by main.rb in metro.svg: a lane per branch, oldest commit on the left.
require 'json'
require 'cgi'
require_relative 'stations'

# Lanes from top to bottom. Lines that share a station are kept close to keep the merges short.
LANES = {
  'NTRT-V' => '#F0826A', 'TRTC-R' => '#F5334F', 'TRTC-BR' => '#C9924A', 'TRTCMG-MK' => '#8FD14F',
  'TRTC-G' => '#1FA97A', 'NTMC-Y' => '#FFDB2E', 'NTRT-K' => '#C9B882', 'TYMC-A' => '#A874D6',
  'TRTC-O' => '#FFB02E', 'TRTC-BL' => '#3D9BE9', 'NTMC-LB' => '#8CCBF2',
}
# When lines share a station, the commit is drawn on the first of these
HOME_ORDER = %w[TRTC-R TRTC-BL TRTC-BR TRTC-G TRTC-O NTMC-Y TYMC-A NTRT-V NTRT-K NTMC-LB TRTCMG-MK]

COL = 42
LEFT = 150
BG = '#0D1117'
Row = Struct.new(:key, :color, :chain, :into, :y) # chain is oldest first; into is the branch point of a spur

def load(name)
  JSON.parse(File.read(File.join(__dir__, "#{name}.json"), encoding: 'UTF-8'))
end

names = {}   # station => [zh, en]
rows = []
titles = {}
LANES.each do |key, color|
  operator, line_id = key.split('-')
  route = load("StationOfLine-#{operator}").find { |r| r['LineID'] == line_id }
  line = load("Line-#{operator}").find { |l| l['LineID'] == line_id }['LineName']
  titles[key] = [line['Zh_tw'], line['En']]
  by_id = route['Stations'].map { |s| [s['StationID'], get_station_name(s)] }.to_h
  route['Stations'].each { |s| names[get_station_name(s)] ||= get_station_names(s) }
  route['Stations'].slice_when { |_, s| BRANCH_POINTS.key?(s['StationID']) }.each do |part|
    into = by_id[BRANCH_POINTS[part.first['StationID']]]
    chain = part.map { |s| get_station_name(s) }
    rows << Row.new(key, color, chain.reverse, into)
  end
end
# The row each commit is drawn on
home = {}
rows.sort_by { |r| HOME_ORDER.index(r.key) }.each { |r| r.chain.each { |s| home[s] ||= r } }

# Link each line into the graph once; anything more would close a loop and becomes a pointer
group = LANES.keys.map { |k| [k, k] }.to_h
root = ->(k) { group[k] == k ? k : root[group[k]] }
crossings = rows.flat_map { |r| r.chain.reject { |s| home[s].equal?(r) }.map { |s| [r, s] } }
joins = {}
crossings.sort_by.with_index { |(r, s), i| [(rows.index(r) - rows.index(home[s])).abs, i] }.each do |r, s|
  a, b = root[r.key], root[home[s].key]
  next if a == b
  group[a] = b
  joins[[r.key, s]] = true
end

# Columns only line up where lanes really merge: a pointer is its own node on its own lane
node = ->(r, s) { home[s].equal?(r) || joins[[r.key, s]] ? s : [r.key, s] }
parents = Hash.new { |h, k| h[k] = [] }
children = Hash.new { |h, k| h[k] = [] }
gap = Hash.new(1)
rows.each do |r|
  nodes = r.chain.map { |s| node[r, s] }
  nodes << r.into if r.into
  nodes.each { |n| parents[n] }
  nodes.each_cons(2) { |older, newer| parents[newer] |= [older]; children[older] |= [newer] }
  # Keep the end of a spur out of the way of a transfer line going down from the station next to it
  spur = rows.find { |o| o.into && home[o.into].equal?(r) }
  r.chain.each_cons(2) do |a, b|
    gap[[a, b]] = 2 if spur && spur.into == b && joins.any? { |(k, s), _| s == a && rows.index { |o| o.key == k } > rows.index(r) }
  end
end

col = {}
visiting = {}
place = lambda do |n|
  col[n] ||= begin
    raise "Cycle at #{n}" if visiting[n]
    visiting[n] = true
    parents[n].map { |p| place[p] + gap[[p, n]] }.max || 0
  end
end
parents.keys.each(&place)
# Pull the start of each branch right, next to the commit that follows it
lead = ->(n) { children[n].size == 1 && parents[n].all?(&lead) }
col.keys.sort_by { |n| -col[n] }.each { |n| col[n] = col[children[n].first] - gap[[n, children[n].first]] if lead[n] }
min = col.values.min
x = ->(r, s) { LEFT + (col[node[r, s]] - min) * COL }

text_width = ->(s) { zh, en = names[s]; [zh.size * 15, en.size * 5.9].max }
h = ->(t) { CGI.escapeHTML(t) }
last_x = rows.flat_map { |r| r.chain.map { |s| x[r, s] } }.max
ref_x = last_x + COL
main_x = ref_x + 440

# Pack the lanes: each one goes as high as its labels allow given what is drawn above them
STEP = 7
floor = Hash.new(90) # x / STEP => lowest y used so far
rows.each_with_index do |r, i|
  needs = [i.zero? ? 0 : rows[i - 1].y + 44]
  hanging = []
  r.chain.each do |s|
    sx, reach = x[r, s], (text_width[s] + (node[r, s] == s ? 0 : 22)) * 0.707 + 12
    if r.into
      hanging << [sx, reach]
    else
      (0..(reach / STEP).ceil).each { |t| needs << floor[sx / STEP + t] + t * STEP + 34 }
    end
  end
  from, to = x[r, r.chain.first], r.into ? x[home[r.into], r.into] : ref_x + 340
  (from / STEP - 10..to / STEP).each { |c| needs << floor[c] + 24 } unless r.into
  r.y = needs.max.round
  (from / STEP - 10..to / STEP).each { |c| floor[c] = [floor[c], r.y + 8].max }
  hanging.each do |sx, reach|
    (0..(reach / STEP).ceil).each { |t| c = sx / STEP + t; floor[c] = [floor[c], r.y + t * STEP + 34].max }
  end
end
main_y = rows[rows.size / 2].y
bottom = floor.values.max

curve = ->(x1, y1, x2, y2) { m = (x1 + x2) / 2; "C#{m},#{y1} #{m},#{y2} #{x2},#{y2}" }

paths, links, dots, labels, refs = [], [], [], [], []
rows.each do |r|
  d = "M#{x[r, r.chain.first]},#{r.y}L#{x[r, r.chain.last]},#{r.y}"
  if r.into
    ix, iy = x[home[r.into], r.into], home[r.into].y
    d << "L#{ix - COL},#{r.y}" << curve[ix - COL, r.y, ix, iy]
  else
    ref = "#{r.key} #{titles[r.key].join(' ')}".tr(' ', '-')
    # When a line ends on another line's newest commit, both branches point at that one commit
    head = r.chain.last
    same = joins[[r.key, head]] && home[head].chain.last == head
    rx = same ? x[r, head] + COL / 2 : ref_x
    w = ref.each_char.sum { |c| c.ascii_only? ? 7.9 : 13.5 } + 22
    refs << %(<rect x="#{rx}" y="#{r.y - 13}" width="#{w.round}" height="26" rx="13" fill="#{r.color}"/><text x="#{rx + 11}" y="#{r.y + 5}" fill="#{BG}">#{h[ref]}</text>)
    d << "L#{main_x - 110},#{r.y}" << curve[main_x - 110, r.y, main_x, main_y] unless same
  end
  paths << %(<path stroke="#{r.color}" d="#{d}"/>)

  first = r.chain.first
  unless r.into
    labels << %(<text x="#{x[r, first] - 16}" y="#{r.y + 5}" text-anchor="end" fill="#{r.color}" font-size="13">#{h[titles[r.key].first]}</text>)
  end

  r.chain.each do |s|
    sx = x[r, s]
    zh, en = names[s]
    pointer = node[r, s] != s
    shared = rows.count { |o| o.chain.include?(s) } > 1
    fill = pointer ? home[s].color : shared ? '#fff' : BG
    dots << %(<circle cx="#{sx}" cy="#{r.y}" r="#{shared ? 8.5 : 6.5}" fill="#{fill}" stroke="#{r.color}" stroke-width="#{shared ? 4 : 3.5}"><title>#{h["#{zh} #{en}"]}</title></circle>)
    if joins[[r.key, s]] # each line's color runs to the middle
      middle = (r.y + home[s].y) / 2
      [r, home[s]].each { |o| links << %(<path stroke="#{o.color}" d="M#{sx},#{o.y}V#{middle}"/>) }
    end

    tx, ty, angle = r.into ? [sx + 4, r.y + 20, 45] : [sx + 8, r.y - 14, -45]
    color, en_color = pointer ? [home[s].color] * 2 : ['#E6EDF3', '#8B949E']
    arrow = pointer ? '<tspan dx="4" font-weight="700">→</tspan>' : ''
    labels << %(<text x="#{tx}" y="#{ty}" transform="rotate(#{angle} #{tx} #{ty})" fill="#{color}">#{h[zh]}#{arrow}<tspan x="#{tx}" dy="13" font-size="10.5" fill="#{en_color}">#{h[en]}</tspan></text>)
  end
end

width = main_x + 170
height = bottom + 40
svg = []
svg << %(<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 #{width} #{height}" font-family="'PingFang TC','Noto Sans TC','Microsoft JhengHei','Helvetica Neue',Arial,sans-serif">)
svg << '<title>Taipei Metro in Git</title>'
svg << %(<rect width="#{width}" height="#{height}" fill="#{BG}"/>)
svg << %(<text x="48" y="66" font-size="34" font-weight="700" fill="#E6EDF3">Taipei Metro in Git</text>)
svg << %(<text x="48" y="96" font-size="16" fill="#8B949E">#{names.size} stations as commits, #{LANES.size} lines as branches, oldest on the left. Vertical lines join the same station on two lines; an arrow means it is also on the line of that color.</text>)
svg << '<g fill="none" stroke-width="4.5" stroke-linecap="round" stroke-linejoin="round">' << paths << '</g>'
svg << '<g fill="none" stroke-width="4.5">' << links << '</g>'
svg << dots
svg << %(<g font-size="15" stroke="#{BG}" stroke-width="4" stroke-linejoin="round" paint-order="stroke">) << labels << '</g>'
svg << %(<g font-family="Menlo,Consolas,'PingFang TC',monospace" font-size="13" font-weight="600">) << refs << '</g>'
svg << %(<circle cx="#{main_x}" cy="#{main_y}" r="11" fill="#fff" stroke="#E6EDF3" stroke-width="4"/>)
svg << %(<text x="#{main_x + 24}" y="#{main_y}" font-size="17" font-weight="700" fill="#E6EDF3">Start Here<tspan x="#{main_x + 24}" dy="20" font-family="Menlo,Consolas,monospace" font-size="13" fill="#8B949E">main</tspan></text>)
svg << '</svg>'
File.write(File.join(__dir__, 'metro.svg'), svg.flatten.join("\n") + "\n")
puts "Wrote metro.svg (#{names.size} stations, #{joins.size} transfers, #{crossings.size - joins.size} pointers, #{width}x#{height})"
