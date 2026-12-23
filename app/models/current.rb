# Values that belong to the current request or job. Rails resets them when each one ends.
class Current < ActiveSupport::CurrentAttributes
  attribute :user
end
