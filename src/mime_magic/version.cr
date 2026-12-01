module MimeMagic
  # Version of the shard.
  VERSION = {{ `shards version "#{__DIR__}"`.chomp.stringify }}
end
