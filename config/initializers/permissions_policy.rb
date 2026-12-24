# Be sure to restart your server when you modify this file.

# Turn off the browser features that MarkUs does not use, for its own pages and for the pages it embeds.
# Rails' permissions_policy setting sends the older Feature-Policy header, so this sets the current header directly.
# See https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/Permissions-Policy
Rails.application.config.action_dispatch.default_headers['Permissions-Policy'] =
  %w[camera display-capture geolocation microphone midi payment serial usb].map { |feature| "#{feature}=()" }.join(', ')
