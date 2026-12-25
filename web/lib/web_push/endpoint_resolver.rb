require "ipaddr"
require "resolv"

module WebPush
  module EndpointResolver
    BLOCKED_RANGES = [
      IPAddr.new("0.0.0.0/8"),
      IPAddr.new("10.0.0.0/8"),
      IPAddr.new("100.64.0.0/10"),
      IPAddr.new("127.0.0.0/8"),
      IPAddr.new("169.254.0.0/16"),
      IPAddr.new("172.16.0.0/12"),
      IPAddr.new("192.0.0.0/24"),
      IPAddr.new("192.0.2.0/24"),
      IPAddr.new("192.168.0.0/16"),
      IPAddr.new("198.18.0.0/15"),
      IPAddr.new("198.51.100.0/24"),
      IPAddr.new("203.0.113.0/24"),
      IPAddr.new("224.0.0.0/4"),
      IPAddr.new("240.0.0.0/4"),
      IPAddr.new("::/128"),
      IPAddr.new("::1/128"),
      IPAddr.new("fc00::/7"),
      IPAddr.new("fe80::/10"),
      IPAddr.new("ff00::/8"),
      IPAddr.new("2001:db8::/32")
    ].freeze

    class << self
      def resolve_public_ip(host)
        return nil if host.blank?

        addresses = Resolv.getaddresses(host)
        return nil if addresses.empty?

        public_addresses = addresses.filter_map do |address|
          ip = parse_ip(address)
          return nil unless ip && public_ip?(ip)

          ip.to_s
        end

        public_addresses.first
      rescue Resolv::ResolvError
        nil
      end

      def public_ip?(ip)
        ip = parse_ip(ip) unless ip.is_a?(IPAddr)
        return false unless ip

        normalized = ip.ipv4_mapped? ? ip.native : ip
        BLOCKED_RANGES.none? { |range| range.include?(normalized) }
      end

      private
        def parse_ip(address)
          IPAddr.new(address.to_s)
        rescue IPAddr::InvalidAddressError
          nil
        end
    end
  end
end
