# Station naming and branch fixes shared by main.rb and visualize.rb

# TDX lists branch stations after the end of the main line. This maps the first
# station of each branch to the station where it actually leaves the main line.
BRANCH_POINTS = {
  'G03A' => 'G03', # 小碧潭 from 七張
  'R22A' => 'R22', # 新北投 from 北投
  'O50' => 'O12',  # 三重國小 from 大橋頭
  'V28' => 'V09',  # 台北海洋大學 from 濱海沙崙
}

# Operators spell shared stations differently, so normalize the names to merge them.
def get_station_names(station)
  zh = station["StationName"]["Zh_tw"].tr('臺', '台')
  en = station["StationName"]["En"]
  # Keep names like 台北車站 (Taipei Main Station) as they are
  if zh.end_with?('站') && !zh.end_with?('車站')
    zh = zh.chomp('站')
    en = en.sub(/ Station\z/, '')
  end
  [zh, en]
end

def get_station_name(station)
  zh, en = get_station_names(station)
  # Git does not allow a tag name to end with a dot
  "#{zh}-#{en.gsub(/[ ']/, '_').sub(/\.+\z/, '')}"
end
