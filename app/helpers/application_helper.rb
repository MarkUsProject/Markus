# Methods added to this helper will be available to all templates in the application.
module ApplicationHelper
  # Maximum number of characters in a flash message's text; longer messages are truncated.
  # Flash messages are stored in the session cookie (limited to 4KB) or sent in response headers,
  # so long messages can cause a CookieOverflow error or an oversized response.
  MAX_FLASH_MESSAGE_LENGTH = 1000

  # A more robust flash method. Easier to add multiple messages of each type:
  # :error, :success, :warning and :notice
  def flash_message(type, text = '', flash_type = flash, **kwargs)
    return if text.nil?

    available_types = [:error, :success, :warning, :notice]
    # If type isn't one of the four above, we display it as :notice.
    # We don't want to suppress the message, which is why we pick a
    # type, and :notice is the most neutral of the four
    type = :notice unless available_types.include?(type)
    # If a flash with that type doesn't exist, create a new array
    flash_type[type] ||= []
    content = if kwargs.empty?
                "<p>#{flash_html(text)}</p>"
              else
                render_to_string(**kwargs).split("\n").join
              end
    # If the message doesn't already exist, add it
    flash_type[type].push(content) unless flash_type[type].include?(content)
  end

  # Returns the text of a flash message as HTML. Text marked html_safe (such as a translation of a key
  # ending in _html) is kept as it is. Any other text is truncated, then escaped.
  def flash_html(text)
    text = text.to_s
    text = ERB::Util.html_escape(text.truncate(MAX_FLASH_MESSAGE_LENGTH)) unless text.html_safe?
    text.to_str.gsub("\n", '<br/>')
  end

  # A version of flash_message using flash.now instead. This makes the flash
  # available only for the current action.
  def flash_now(type, text = '', **kwargs)
    flash_message(type, text, flash.now, **kwargs)
  end

  # A version of flash_message that accepts an ActionPolicy authorization result
  # instead of a message. The result is used to get failure messages and those
  # messages are added to the flash hash. If +most_specific+ is true, then only
  # the last error message is added to the flash hash.
  #
  # If the result is a success, this method does nothing. The result is then returned.
  def flash_allowance(type, result, flash_type = flash, most_specific: false)
    full_messages = result.reasons.full_messages
    full_messages = [full_messages.last] if most_specific
    message = full_messages.join("\n")
    message = result.message if message.blank?
    flash_message(type, message, flash_type) unless result.value
    result
  end

  def flash_csv_result(result)
    flash_message(:error, result[:invalid_lines]) unless result[:invalid_lines].empty?
    flash_message(:success, result[:valid_lines]) unless result[:valid_lines].empty?
  end

  def markdown(text)
    options = { filter_html: false, hard_wrap: true,
                link_attributes: { rel: 'nofollow', target: '_blank' },
                space_after_headers: true, fenced_code_blocks: true,
                escape_html: true }
    extensions = { autolink: true }
    renderer = Redcarpet::Render::HTML.new(options)
    markdown = Redcarpet::Markdown.new(renderer, extensions)
    sanitize markdown.render(text) unless text.nil?
  end

  def yield_content!(content_key)
    view_flow.content.delete(content_key)
  end

  def inline_svg_data_uris(html)
    html.to_s.gsub(%r{<img\b[^>]*?\bsrc=(["'])data:image/svg\+xml;base64,([^"']+)\1[^>]*?>}i) do
      svg = Base64.decode64(Regexp.last_match(2)).force_encoding('UTF-8')
      svg.sub(/\A.*?(?=<svg)/m, '')   # drop the <?xml?> prolog / DOCTYPE / comments
    end
  end
end
