---
permalink: /administrators/configuration/
title: Configuration
nav_order: 3
parent: Administrators
---
# Configuration Settings
{: .no_toc }

## Table of contents
{: .no_toc .text-delta }

- TOC
{:toc}

*new in version 1.12.0*: Custom configuration settings for MarkUs can be set by adding a `config/settings.local.yml` file.
Values in this file are described below and will override any default values in the `config/settings.yml` or the environment specific files in `config/settings`.

## Default Values

To show the default values for your environment, run the following command in the root directory of the installed MarkUs instance:

```sh
echo 'puts JSON.parse(Settings.to_json).to_yaml' | NO_SCHEMA_VALIDATE=1 NO_INIT_SCHEDULER=1 bundle exec rails console
```

By specifying `NO_SCHEMA_VALIDATE` an error will not be raised if a required key is missing.
By specifying `NO_INIT_SCHEDULER` an error will not be raised if MarkUs can't connect to a redis instance (not required for this task).

## Settings

### Rails Specific Settings

All values under the `rails:` key are used to set the `Rails.configuration` object when the app starts.

For example, the `queue_adapter` option sets `Rails.configuration.queue_adapter`, and `asset_host` sets `Rails.configuration.action_mailer.asset_host`. For full details see [Rails Guides](https://guides.rubyonrails.org/configuring.html)

The default values for these should be good enough for most applications.

```yaml
rails:
  time_zone: # time zone string (supported by ActiveSupport::TimeZone)
  cache_classes: # boolean indicating whether classes should be reloaded if they change
  eager_load: # boolean indicating whether to eager load namespaces
  consider_all_requests_local: # boolean indicating whether to display detailed debugging information on an error
  hosts: # (optional) list of hosts to allow when checking for Host header attacks (if empty, no checks are made)
  active_record_encryption: # (optional, recommended) keys for encrypting secrets in the database (see "Database Encryption" below)
    primary_key:
    deterministic_key:
    key_derivation_salt:
    support_unencrypted_data: # boolean indicating whether to read secrets saved before encryption was set up (default: true)
  force_ssl: # boolean indicating that all traffic must be sent over ssl
  log_level: # log level (one of: debug info warn error fatal unknown)
  cache_store: # cache store name (redis_cache_store is recommended because MarkUs already uses redis elsewhere)
  active_job:
    queue_adapter: # queue adapter name (supported by ActiveJob::QueueAdapters) (Resque is recommended because MarkUs already uses redis elsewhere)
  assets:
    prefix: # relative path from the rails root to write compiled assets to
  active_record:
    verbose_query_logs: # boolean indicating whether to write verbose query logs
  session_store:
    type: # session store name (supported by ActionDispatch::Session)
    args: # hash of arguments used to initialize the session store class (this may vary by type. See ActionDispatch::Session documentation for details)
  action_mailer:
    delivery_method: # action mailer delivery method (supported by ActionMailer::Base)
    default_url_options: # options used to build links to MarkUs in emails (required to send emails that contain links)
      host: # public host name of the MarkUs server, including the port if it is not the default (for example: markus.example.com)
    asset_host: # public URL of the MarkUs server, used to load images in emails (for example: https://markus.example.com)
    perform_deliveries: # boolean indicating whether to send mail or not
    deliver_later_queue_name: # name of queue used to send mail as a background job
    sendmail_settings: # (required if delivery_method == sendmail) hash containing sendmail settings
    smtp_settings: # (required if delivery_method == SMTP) hash containing SMTP settings
    file_settings: # (required if delivery_method == file) hash containing file settings
  active_support:
    deprecation: # string indicating where to write deprecation warnings (See ActiveSupport::Deprecation::Behavior for details)
  action_controller:
     perform_caching: # boolean indicating whether to enable fragment caching (enable this for production only)
     default_url_options: # options used to build links to MarkUs outside of a web request, such as the issuer URL in LTI token requests (required if LTI is used). When set, these also replace the request's host in the Rails Performance dashboard links.
       host: # public host name of the MarkUs server (for example: markus.example.com)
       port: # (optional) port of the MarkUs server, if it is not the default
  action_cable:
     web_socket_allowed_request_origins: # list of hosts to allow websocket upgrades from. Override in settings/production.yml
```

### Puma settings

[Puma](https://github.com/puma/puma) is an http server for ruby and the default http server used by Rails applications (like MarkUs). MarkUs allows for some configuration of the puma processes through this file with the following settings:

```yaml
puma:
  workers: # the number of worker processes (if this value is more than zero, puma with run in "cluster mode")
  min_threads: # the minimum number of threads per worker process
  max_threads: # the maximum number of threads per worker process
  worker_timeout: # the amount of time in seconds that a puma worker can sit idle before it is restarted, (this cannot be set below 6 seconds)
```

### MarkUs settings

```yaml
queues:
  default: # name of the queue to use as default for background jobs (see "Additional Queue Names" below)
redis:
  url: # url of a running redis database
validate_file: # (See "User Authentication Options" below)
remote_validate_file: # (See "User Authentication Options" below)
validate_ip: # (See "User Authentication Options" below)
validate_custom_status_message: # (See "User Authentication Options" below)
validate_user_not_allowed_message: # (See "User Authentication Options" below)
incorrect_login_message: # (See "User Authentication Options" below)
remote_auth_login_url: # (See "User Authentication Options" below)
remote_auth_login_name: # (See "User Authentication Options" below)
local_auth_login_name: # (See "User Authentication Options" below)
local_auth_login_secondary: # (See "User Authentication Options" below)
logout_redirect: # (See "User Authentication Options" below)
student_csv_order: # column order of student csv upload file (choices are: user_name, last_name, first_name, section_name, id_number, email)
jupyter_server:
  hosts: # list of host names of servers running jupyterhub that are allowed to connect to this instance of MarkUs (each must start with https:// unless allow_http is true)
  allow_http: # boolean indicating whether the jupyterhub hosts may use http (default: false). MarkUs sends a jupyterhub token to these hosts, so set this to true only for local development or a trusted local network.
repository:
  type: # repository type used to store student submissions. Choose from 'git', 'mem'. 'git' is preferred since 'mem' is not persistent and should only be used for testing.
  url: # base url used to remotely access a repository over http/https
  ssh_url: # (required if enable_key_storage == true) base url used to remotely access a repository over ssh
  is_repository_admin: # boolean indicating whether MarkUs manages repositories
  markus_git_shell: # (required if type == git and enable_key_storage == true) absolute path to the markus-git-shell.sh script (can be found in lib/repo/) on the ssh server (see the Installation page for more details).
session_timeout: # duration of a user's session (in seconds). This setting is ignored if users log in with remote user authentication (See "User Authentication Options" below for more details)
enable_key_storage: # boolean indicating whether to allow ssh public key uploads (see the Installation page for more details).
logging: # (See the "Logging" page for more details)
  log_file: # relative path (from the MarkUs root) to the log file
  format: # format of each log entry (choose from: json, default, color)
  tag_with_usernames: # boolean indicating whether to tag each request written to the logs with the user_name of the user who made the request (note: this requires that rails.session_store.type == 'cookie_store')
scanned_exams:
  enabled: # boolean indicating whether to enable scanned exams (default: true; requires the python dependencies in requirements-scanner.txt, see the Installation page)
resque_scheduler: # configuration for scheduling background jobs (this section can be omitted entirely)
autotest:
  allow_http: # boolean indicating whether new autotester urls may use http (default: false). MarkUs sends its API key to the autotester, so set this to true only for local development or a trusted local network.
  student_test_buffer_minutes: # maximum number of minutes between student tests (see "Student Tests" below)
  max_batch_size: # maximum number of tests to send to the markus-autotesting server in a single batch
  default_url: # (optional) url of a markus-autotesting server that new courses are connected to by default (see "Default Autotester" below)
  domains: # list of hosts that new autotester urls may use (default: [], which allows every host). MarkUs sends its API key to the autotester, so set this to the hosts of your autotesters. Autotester urls saved before the list is set keep working.
i18n:
  available_locales: # list of locale strings (Note that 'en' is the only option that is supported)
  default_locale: # locale string to use as default (must be one of the options in available_locales)
python: # (optional) location of the python executable where MarkUs's python dependencies are installed (if not set, python3 will be used)
nbconvert_enabled: # boolean indicating whether to render Jupyter notebooks as HTML and include them in PDF downloads of results (default: true; requires the python dependencies in requirements-jupyter.txt, see the Installation page)
rails_performance:
  enabled: # boolean whether to enable the rails performance dashboard (See the "Admin Guide" page for more information about this dashboard)
  duration: # duration in minutes for rails performance to store data for monitoring
telemetry:
  enabled: # boolean whether to send OpenTelemetry traces of requests and background jobs (for development, see "Viewing Traces in Development" in the developer docs)
  endpoint: # base URL of the OTLP/HTTP endpoint traces are sent to
exception_notification:
  enabled: # boolean indicating whether to enable email notifications when errors occur (See "Error Notification Emails" below for more details)
  sender: # email address string with which to email error notifications
  sender_display_name: # sender display name for recipients to see
  email_prefix: # string text to prefix to the error subject line that summarizes the error
  recipients: # list of string email addresses who will receive error notification emails
file_storage:
  default_root_path: # absolute path to a directory where MarkUs can write and store files
  scanned_exams: # (optional) absolute path to a directory where MarkUs can store scanned exam files (if null, a subdirectory under the default_root_path will be used)
  starter_files: # (optional) absolute path to a directory where MarkUs can store starter files (if null, a subdirectory under the default_root_path will be used)
  autotest: # (optional) absolute path to a directory where MarkUs can store autotest files (if null, a subdirectory under the default_root_path will be used)
  lti: # (optional) absolute path to a directory where MarkUs can store lti key files (if null, a subdirectory under the default_root_path will be used)
  repos: # (optional) absolute path to a directory where MarkUs can store repositories (if null, a subdirectory under the default_root_path will be used)
```

## Additional queue names

By default, background jobs will be run using the queue specified by the

```yaml
queue:
  default:
```

setting. If you would like to use different queue names for different background jobs, you can specify additional keys (the background job name written in snake case) under the `queue:` key.

For example, the following configuration:

```yaml
queue:
  default: default
  autotest_specs_job: specs_queue
  split_pdf_job: some_other_one
```

Will run all background jobs using a queue named "default" except for `AutotestSpectsJob` which will use a queue named "specs_queue" and `SplitPdfJob` which will use a queue named "some_other_one".

## Scheduled background jobs

MarkUs uses the [resque-scheduler gem](https://github.com/resque/resque-scheduler) to schedule background jobs. The configuration is nested under the settings key `resque_scheduler`, and can be omitted entirely.

We recommend scheduling the `CleanTmpJob` to regularly clean the MarkUs `tmp/` folder. Here is a sample configuration:

```yaml
resque_scheduler:
  CleanTmpJob:
    class: ActiveJob::QueueAdapters::ResqueAdapter::JobWrapper
    queue: DEFAULT_QUEUE
    every: 2d  # run every two days
    # never: "* * * * * *"  # replace every: with never: if you want to run the job manually
    args:
      job_class:  CleanTmpJob
      arguments:
        - 5184000  # 60 days, in seconds; see CleanTmpJob documentation for details
```

## Student Tests

Students are only allowed to run one test at a time. This means that a student must wait until the results from a previous test have returned before they can run another one. If a test result never returns (because of an unexpected error) a student will instead have to wait `student_test_buffer_minutes` before they can run a new test.

## Default Autotester

If you wish new courses to be connected to an autotester by default, set `autotest.default_url` to the url of a markus-autotesting server. When this key is set:

- The autotester url field on the admin course creation form is pre-filled with this url, so a course created by an admin is connected to this autotester unless the admin changes or clears the field.
- A course created through the API (`POST /api/courses`) is connected to this autotester unless the request includes its own `autotest_url` parameter (see the [API documentation](../technical-guides/restful-api.md#post-apicourses)).
- Every course created through LTI is connected to this autotester automatically, as if an admin had set the course's autotester url.

If this key is not set, the autotester url must be set manually for each new course.

A new autotester url must start with `https://` unless `autotest.allow_http` is true. Autotester urls saved before this rule keep working.

## User Authentication Options

When a user logs in to MarkUs they can be authenticated in one of two ways:

1. Local authentication: their username, password, and (optionally) their IP address are sent to the stdin pipe of a script file on disk. If that script exits with a 0, the user is authenticated.
2. Remote authentication: some other service (such as a Single Sign-on provider) authenticates the user's user name and password for MarkUs. If the user is authenticated by this service, the user's user name should be sent in the request header as the value of the "HTTP_X_FORWARDED_USER" key (see Installation instructions for more details).

Once a user is authenticated, using one of the two methods above, MarkUs will check if there is a user with the given user name in the database. If so, the user will be logged in.

MarkUs can be set up to use only one of the authentication options or both depending on which settings are enabled:

**To enable local authentication, set the following settings:**

- `validate_file:` an absolute path to a script that expects input from stdin (user name, password, and IP address; separated by "\n") and returns 0 if the user is authenticated and any other positive integer otherwise.
- `validate_ip:` a boolean value indicating whether MarkUs should send the IP address of the current user to stdin of the validate_file script. If false, only the user name and password will be sent.
- `validate_user_not_allowed_message:` a message to display to users when the validate_file script returns 0 (they are authenticated) but there is no user with the given user name in the MarkUs database. If this is not set, a generic "Login failed" message will be shown.
- `local_auth_login_name:` when a user visits the login page, they will see a button that says "Login with MarkUs authentication". This variable customizes this message. For example the button will read "Login with My super secret method" if the setting is:

```yaml
local_auth_login_name: My super secret method
```

- `local_auth_login_secondary:` a boolean value that only has an effect when both local and remote authentication are enabled. By default (`false`), the login page shows the local and remote login options as two equally prominent buttons. If `true`, the remote login button is shown first as the main way to log in, and local login appears below it as a small link that expands the user name and password form. This is useful when only a few users (for example, administrators) log in with local authentication.

- `validate_custom_status_message:` a hash containing exit statuses (integers) as keys and user facing messages (strings) as values. This allows you to choose what message is displayed to your users depending on the exit status returned by the validate_file script. For example, lets say your validate_file script checks if a user name contains whitespace characters and warns the user if so, you could have the following in your settings:

```yaml
validate_custom_status_message:
  "7": "User names cannot contain whitespace"
```

**To enable remote authentication, set the following settings:**

- `remote_auth_login_url:` The url of a remote authentication service. MarkUs will redirect the user to this URL when logging in and the service should redirect the user back on a successful login (depending on the behaviour of the specific service).
- `remote_auth_login_name:` when a user visits the login page, they will see a button that says "Login with remote authentication". This variable customizes this message. For example the button will read "Login with shibboleth" if the setting is:

```yaml
local_auth_login_name: shibboleth
```

Additionally, MarkUs can be set to restrict remote logins based on username and/or IP when using remote authentication.

**To enable restricted remote authentication, set the following setting:**

- `remote_validate_file:` an absolute path to a script that expects input from stdin (user name, password (blank), and IP address; separated by "\n") and returns 0 if the user is authenticated and any other positive integer otherwise.

### Logout redirect

The `logout_redirect` setting determines where the user will be redirected when they log out of MarkUs. It can be one of `DEFAULT`, `NONE`, or a URL.

- `DEFAULT`: the user will be redirected to MarkUs' login page
- `NONE`: MarkUs will render a 404 error page
- URL: MarkUs will redirect the user to this URL

## Environment variables

All settings described above can also be set using environment variables. Environment variables start with `MARKUS__` followed by each nested YAML key separated by `__`. For example,

```sh
MARKUS__REDIS__URL=redis://localhost:6379/1
```

is equivalent to setting this in a yml file:

```yaml
redis:
  url: 'redis://localhost:6379/1'
```

Any setting set by an environment variable will override a setting set in a yml file.

One setting option can only be changed by an environment variable. To set the relative url root for your MarkUs instance, you must set the `RAILS_RELATIVE_URL_ROOT` environment variable. For example, if your relative url root is `/csc108` then you can start the rails server as:

```sh
RAILS_RELATIVE_URL_ROOT=/csc108 bundle exec rails server
```

## Database Encryption

MarkUs encrypts secrets that it stores in the database, such as the API key each autotester gives it. Encryption uses the three keys under `rails.active_record_encryption`. Without them, these secrets stay in plain text, and MarkUs logs a warning each time it starts.

To set up encryption:

1. Make the keys with `bin/rails db:encryption:init`. Keep a copy with your database backups: without the keys, MarkUs cannot read the encrypted secrets.
2. Set them in your settings file, or with environment variables such as `MARKUS__RAILS__ACTIVE_RECORD_ENCRYPTION__PRIMARY_KEY`. MarkUs stops at start when `primary_key` or `key_derivation_salt` is set without the other.
3. Restart MarkUs, then encrypt the secrets saved before this step:

```console
bundle exec rake markus:encrypt_autotest_keys
```

4. Set `rails.active_record_encryption.support_unencrypted_data` to `false` and restart MarkUs. MarkUs then raises an error when it reads a secret that is still in plain text.

Secrets saved before encryption was set up keep working while `support_unencrypted_data` is `true` (the default). Run the task before you set it to `false`: the task reads the plain text secrets too.

## Error Notification Emails

If you wish to be informed when a user encounters a server error whilst using MarkUs, you can configure MarkUs to email you whenever such an error event happens along with its details. To do so, under the `exception_notification` settings, set the `enabled` setting to true. Be sure to then specify a `sender` email address and a list of `recipients` addresses. You can also optionally set a `sender_display_name` and an `email_prefix`.

Note that in order for this feature to work, you **must** have ActionMailer [configured](https://guides.rubyonrails.org/action_mailer_basics.html) to send emails. This means that you must select an ActionMailer `delivery_method` with the appropriate settings, and you must also set `perform_deliveries` to true. You will be unable to send or receive error notification emails otherwise.

This feature informs you of all uncaught exceptions that occur in the MarkUs backend. In order to possibly avoid filling recipient inboxes with a lot of the same error notifications, email notifications are sent after every `2**n` occurrences of the same error. For more details, visit the [exception notification](https://github.com/smartinez87/exception_notification) gem homepage with which we use to provide you this feature.

## LTI Settings

>**Note**: LTI routes are not enabled in production by default. To enable them, you must edit `routes.rb` file.

If you wish to use Learning Tools Interoperability (LTI) with MarkUs, you'll need to configure the LTI settings as follows

- `lti.domains` must be a whitelist of all hosts you expect to receive LTI launches from.
- `lti.token_endpoint` must be the url used to generate an LTI credentials token for the external platform. It must start with `https://` unless `lti.allow_http` is true. LTI platform urls must also use https unless `lti.allow_http` is true.
- `lti.allow_http` (required) lets the LTI site and its token link use http. Use `false` in production. Use `true` on your own machine.
- `lti.sync_schedule` must be a cron schedule dictating when MarkUs should attempt to automatically sync its roster via LTI.

You must also create a private key for generating JavaScript Web Tokens to sign LTI requests.
A private key can be automatically created with the `markus:lti_key` rake task (see "LTI Key Rotation" below).

If you wish to filter course creation requests from LTI deployments, add the following keys:

- `lti.course_filter_file` must be the absolute path to a Ruby file that defines a method `LtiConfig::allowed_to_create_course?(lti_deployment)`, which takes an `LtiDeployment` model instance and returns `true` or `false`.
- `lti.unpermitted_new_course_message` must be a message to display if an LTI deployment is rejected by the filter. The message must be a string with interpolation key `%{course_name}`, which will be bound to the `title` field in the launch claim `https://purl.imsglobal.org/spec/lti/claim/context`.
    - Example: `"You are not permitted to create a new MarkUs course for %{course_name}. Please contact your system administrator."`

If you wish courses created from LTI deployments to be connected to an autotester automatically, set `autotest.default_url` (see "Default Autotester" above).

### LTI Key Rotation

MarkUs signs LTI requests with an RSA private key, and publishes the corresponding public key at the `public_jwk` endpoint. The external platform (for example, Canvas) fetches this endpoint to verify those signatures.

Keys are stored as timestamped PEM files in a rotation directory (by default, an `lti/keys` subdirectory under `file_storage.default_root_path`). The newest key is the current signer, and **every** key in the directory is published. This means a key that has been rotated out can still verify assertions that were signed before the rotation, so keys can be rotated without disrupting grade passback or roster syncing.

Rotation is disabled by default. To schedule it automatically, set the following keys:

```yaml
lti:
  rotation:
    enabled: # boolean indicating whether to automatically rotate the LTI signing key (default: false)
    max_age_days: # rotate the current key once it is older than this many days
    overlap_days: # keep a rotated-out key published for this many days before deleting it
    key_dir: # (optional) absolute path to the directory holding the key files (if null, a subdirectory under the default_root_path will be used)
    current_key: # (optional) file name of a specific key to sign with, overriding the default of signing with the newest key (the file must exist in the key directory)
```

When `enabled` is true, the `LtiKeyMaintenanceJob` runs daily. It generates a new key once the current one is older than `max_age_days`, and deletes any key that has been rotated out for longer than `overlap_days`. The current signing key is never deleted.

`overlap_days` should comfortably exceed the lifetime of a signed assertion (one hour) plus however long the platform caches the published keys. Seven days is a safe default.

>**Note**: scheduled rotation requires the `resque-scheduler` process to be running. If your MarkUs instance runs on more than one application server, all of them must share the same key directory.

#### Rake tasks

- `markus:lti_key` generates a new key immediately and makes it the current signer. Use this to create the initial key, or to rotate right away if a key may have been compromised.
- `markus:rotate_if_due` generates a new key only if the current one is older than `max_age_days`.
- `markus:prune_keys` deletes keys that have been rotated out for longer than `overlap_days`.

#### Migrating an existing instance

If your instance predates key rotation, it has a single key at `lti/key.pem`. MarkUs continues to sign with this file if the rotation directory is empty, so upgrading requires no action and nothing is rotated unless you enable it.

To start rotating without changing the key the platform already trusts, copy the existing key into the rotation directory **before** rotating for the first time. Copying preserves the key, and therefore the key id that the platform has already seen:

```sh
mkdir -p <default_root_path>/lti/keys
cp <default_root_path>/lti/key.pem \
   <default_root_path>/lti/keys/lti_key_$(date -u +%Y%m%dT%H%M%SZ).pem
chmod 600 <default_root_path>/lti/keys/lti_key_*.pem
```

Confirm that the `public_jwk` endpoint still serves the same key, then delete the original `lti/key.pem`. Rotating before copying also works, but replaces the published key immediately instead of keeping the previous one available during the overlap window.

## Optional Features

Some optional features require additional software to be installed. After enabling one of these features, run `rails markus:check` to verify that its dependencies are installed (see [Check your installation](installation.md#check-your-installation)).

### Preview RMarkdown Files as HTML

To preview RMarkdown (.Rmd) submission files as rendered HTML instead of displaying the raw RMarkdown source, install [pandoc](https://pandoc.org/) and enable the following setting:

```yaml
rmd_convert_enabled: true
```
