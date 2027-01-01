# Configuration for the 'js-routes' gem

# Automatically update routes.js file
# when routes.rb is changed (other environments generate it when building the JavaScript)
Rails.application.config.middleware.use(JsRoutes::Middleware) if Rails.env.development?

JsRoutes.setup do |config|
  config.url_links = true
  # The relative URL root is set dynamically, once the application JS loads
  # (see the RELATIVE_URL_ROOT constant and its use in application_webpack.js).
  config.prefix = ''
  # Omit query parameters whose value is undefined, instead of sending them with no value
  config.include_undefined_query_parameters = false
end
