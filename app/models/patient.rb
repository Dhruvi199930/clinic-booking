class Patient < ApplicationRecord
  has_many :appointments, dependent: :destroy
  has_one :user, dependent: :nullify

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :name, presence: true
  validates :email, presence: true,
                    uniqueness: true,
                    format: { with: URI::MailTo::EMAIL_REGEXP }

  def to_s
    name
  end
end
