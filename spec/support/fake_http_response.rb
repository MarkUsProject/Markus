# Stands in for a Net::HTTPResponse in specs that stub HTTP requests and only read the response body
FakeHttpResponse = Struct.new(:body) do
  # Net::HTTPResponse#[] returns the value of a response header; these responses have no headers
  def [](_header)
    nil
  end
end
