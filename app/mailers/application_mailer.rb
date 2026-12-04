class ApplicationMailer < ActionMailer::Base
  default from: ENV.fetch("MAILER_FROM", "bookings@clinic.test")
end
