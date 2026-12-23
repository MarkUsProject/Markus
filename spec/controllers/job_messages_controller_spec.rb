describe JobMessagesController do
  shared_examples 'authenticated instructor or TA' do
    describe '.get' do
      let(:job) { Current.set(user: user.user) { ApplicationJob.perform_later } }
      let(:status) { ActiveJob::Status.get(job.job_id) }

      context 'when a job has been enqueued' do
        before do
          status[:status] = status_type
          params = { job_id: job.job_id }
          get_as user, :get, params: params, session: params
        end

        after do
          flash.discard
        end

        context 'when the job failed' do
          let(:status_type) { :failed }

          it 'should flash an error message' do
            expect(flash[:error]).not_to be_nil
          end

          it 'should set the session[:job_id] to nil' do
            expect(request.session[:job_id]).to be_nil
          end

          it 'should remove any progress flash messages' do
            expect(response.headers['X-Message-Discard']).to include 'notice'
          end
        end

        context 'when the job completed successfully' do
          let(:status_type) { :completed }

          it 'should flash an success message' do
            expect(flash[:success]).not_to be_nil
          end

          it 'should set the session[:job_id] to nil' do
            expect(request.session[:job_id]).to be_nil
          end

          it 'should remove any progress flash messages' do
            expect(response.headers['X-Message-Discard']).to include 'notice'
          end
        end

        context 'when the job failed with a message that holds HTML' do
          let(:status_type) { :failed }

          before do
            status[:exception] = { message: %(<img src=x onerror=alert(1)> it's) }
            get_as user, :get, params: { job_id: job.job_id }, session: { job_id: job.job_id }
          end

          it 'should escape the message in the flash and in the response header' do
            escaped = '&lt;img src=x onerror=alert(1)&gt; it&#39;s'
            expect(flash[:error]).to eq ["<p>#{escaped}</p>"]
            expect(response.headers['X-Message-error']).to eq "<p>#{escaped}</p>"
          end
        end

        context 'when the job is queued' do
          let(:status_type) { :queued }

          it 'should flash a notice message' do
            expect(flash[:notice]).to contain_message(I18n.t('poll_job.queued'))
          end

          it 'should not set the session[:job_id] to nil' do
            expect(request.session[:job_id]).to eq job.job_id
          end

          it 'should not remove any progress flash messages' do
            expect(response.headers['X-Message-Discard']).to be_nil
          end
        end

        context 'when the job is working' do
          let(:status_type) { :working }

          it 'should flash a notice message' do
            expect(flash[:notice]).to contain_message(ApplicationJob.show_status(status))
          end

          it 'should not set the session[:job_id] to nil' do
            expect(request.session[:job_id]).to eq job.job_id
          end

          it 'should not remove any progress flash messages' do
            expect(response.headers['X-Message-Discard']).to be_nil
          end
        end
      end

      context 'when another user started the job' do
        let(:job) { Current.set(user: create(:instructor).user) { ApplicationJob.perform_later } }

        before do
          status.update(status: :completed, progress: 1, total: 5)
          get_as user, :get, params: { job_id: job.job_id }
        end

        it 'responds as for a job that was never enqueued' do
          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq('code' => '404', 'message' => I18n.t('poll_job.not_enqueued'))
        end

        it 'leaves the status of the job unchanged' do
          expect(ActiveJob::Status.get(job.job_id)[:progress]).to eq 1
        end
      end

      context 'when the job was enqueued outside a request' do
        let(:job) { ApplicationJob.perform_later }

        it 'responds as for a job that was never enqueued' do
          status[:status] = :working
          get_as user, :get, params: { job_id: job.job_id }
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when no job has been enqueued' do
        before do
          get_as user, :get, params: { job_id: 'a' }
        end

        it 'should flash an error message' do
          expect(flash[:error]).not_to be_nil
        end

        it 'should set the session[:job_id] to nil' do
          expect(request.session[:job_id]).to be_nil
        end
      end
    end
  end

  describe 'When user is an authenticated instructor' do
    let(:user) { create(:instructor) }

    it_behaves_like 'authenticated instructor or TA'
  end

  describe 'When the user is an authenticated TA' do
    let(:user) { create(:ta) }

    it_behaves_like 'authenticated instructor or TA'
  end

  describe 'When an admin has switched to another role' do
    let(:admin) { create(:admin_user) }
    let(:instructor) { create(:instructor) }
    let(:job) { Current.set(user: admin) { ApplicationJob.perform_later } }

    it 'shows the admin the status of a job they started' do
      ActiveJob::Status.get(job.job_id)[:status] = :working
      get_as admin, :get, params: { job_id: job.job_id }, session: { user_name: instructor.user_name }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['status']).to eq 'working'
    end
  end
end
