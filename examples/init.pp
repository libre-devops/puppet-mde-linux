# Install and configure Defender for Endpoint without onboarding it, as in a golden image.
# `puppet apply examples/init.pp`.
class { 'mde_linux':
  onboard        => false,
  managed_config => {
    'antivirusEngine' => { 'enforcementLevel' => 'real_time' },
    'cloudService'    => { 'enabled' => true, 'automaticDefinitionUpdateEnabled' => true },
  },
}
