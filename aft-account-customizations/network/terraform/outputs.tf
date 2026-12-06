output "transit_gateway_id" {
  value = module.network_hub.transit_gateway_id
}

output "segments" {
  value = module.network_hub.segments
}

output "nat_gateway_public_ips" {
  value = module.network_hub.nat_gateway_public_ips
}
