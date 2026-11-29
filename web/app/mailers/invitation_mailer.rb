class InvitationMailer < ApplicationMailer
  after_deliver :print_development_link, if: -> { Rails.env.development? }

  def invite(invitation)
    @invitation = invitation
    @project = invitation.project
    @accept_url = invitation_url(invitation.token)
    mail to: invitation.email_address, subject: "Invitation to #{@project.name}"
  end

  private
    def print_development_link
      $stdout.puts "[Projectile] Invitation #{@accept_url}"
      $stdout.flush
    end
end
