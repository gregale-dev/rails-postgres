class Note < ApplicationRecord
  normalizes :body, with: ->(body) { body.strip }
  validates :body, presence: true, length: { maximum: 1000 }
end
