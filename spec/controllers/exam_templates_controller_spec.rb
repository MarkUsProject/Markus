describe ExamTemplatesController do
  # TODO: add 'role is from a different course' shared tests to each route test below
  let(:exam_template) { create(:exam_template_midterm) }
  let(:course) { exam_template.course }

  shared_examples 'An authorized instructor or grader managing exam templates' do
    describe '#index' do
      before { get_as user, :index, params: { course_id: course.id, assignment_id: exam_template.assignment.id } }

      it('should respond with 200') { expect(response).to have_http_status :ok }
    end

    describe '#create' do
      let(:file_io) { fixture_file_upload('scanned_exams/midterm1-v2-test.pdf', 'application/pdf') }
      let(:params) do
        { create_template: { file_io: file_io, name: 'Template 1' },
          assignment_id: exam_template.assignment.id, course_id: course.id }
      end

      before { post_as user, :create, params: params }

      it('should respond with 302') { expect(response).to have_http_status :found }
    end

    describe '#create with a name that is too long' do
      let(:file_io) { fixture_file_upload('scanned_exams/midterm1-v2-test.pdf', 'application/pdf') }
      let(:params) do
        { create_template: { file_io: file_io, name: 'Test_Midterm_Exam_Template_V2' },
          assignment_id: exam_template.assignment.id, course_id: course.id }
      end

      before { post_as user, :create, params: params }

      it 'does not create an ExamTemplate' do
        expect(ExamTemplate.find_by(name: 'Test_Midterm_Exam_Template_V2')).to be_nil
      end

      it 'displays a flash error about name length' do
        expect(flash[:error].first).to include('Name must be at most 20 characters')
      end
    end

    describe '#create with empty filename' do
      let(:file_io) { fixture_file_upload('scanned_exams/midterm1-v2-test.pdf', 'application/pdf') }
      let(:params) do
        { create_template: { file_io: file_io, name: '' },
          assignment_id: exam_template.assignment.id, course_id: course.id }
      end

      before { post_as user, :create, params: params }

      it('should create an ExamTemplate with a default name') do
        expect(ExamTemplate.count).to eq 1
        created_template = ExamTemplate.last
        expect(created_template.name).to eq 'midterm1-v2-test' # default name should be the filename w/ no extension
      end

      it('should respond with 302') { expect(response).to have_http_status :found }
    end

    describe '#create without specified content type' do
      let(:file_io) { fixture_file_upload('scanned_exams/midterm1-v2-test.pdf') }
      let(:params) do
        { create_template: { file_io: file_io, name: '' },
          assignment_id: exam_template.assignment.id, course_id: course.id }
      end

      before { post_as user, :create, params: params }

      it 'flashes an exam template create failure error message' do
        expect(flash[:error]).to have_message(I18n.t('exam_templates.create.failure'))
      end
    end

    describe '#edit' do
      it 'should respond with 200 with html format' do
        get_as user, :edit, format: 'html', params: { course_id: course.id, id: exam_template.id }
        expect(response).to have_http_status :ok
      end

      it 'should respond with 200 with js format' do
        get_as user, :edit, format: 'js', params: { course_id: course.id, id: exam_template.id }
        expect(response).to have_http_status :ok
      end
    end

    describe '#update' do
      before { put_as user, :update, params: params }

      context 'when updating the exam template name' do
        let(:params) do
          { exam_template: { name: 'test-template' },
            id: exam_template.id, course_id: course.id }
        end

        it 'updates the exam template name' do
          expect(exam_template.reload.name).to eq 'test-template'
        end

        it 'responds with 302' do
          expect(response).to have_http_status :found
        end
      end

      context 'when updating with a name that is too long' do
        let(:params) do
          { exam_template: { name: 'Test_Midterm_Exam_Template_V2' },
            id: exam_template.id, course_id: course.id }
        end

        it 'does not update the exam template name' do
          original_name = exam_template.name
          expect(exam_template.reload.name).to eq original_name
        end

        it 'displays a flash error about name length' do
          expect(flash[:error].first).to include('Name must be at most 20 characters')
        end

        it 'responds with 302' do
          expect(response).to have_http_status :found
        end
      end

      context 'when replacing the exam template file with a PDF file' do
        let(:file_io) { fixture_file_upload('scanned_exams/midterm1-v2-test.pdf') }
        let(:params) do
          { exam_template: { new_template: file_io },
            id: exam_template.id, course_id: course.id }
        end

        it 'updates the exam template file' do
          expect(exam_template.reload.filename).to eq 'midterm1-v2-test.pdf'
        end

        it 'responds with 302' do
          expect(response).to have_http_status :found
        end
      end

      context 'when replacing the exam template file with a non-PDF file' do
        let(:file_io) { fixture_file_upload('page_white_text.png') }
        let(:params) do
          { exam_template: { new_template: file_io },
            id: exam_template.id, course_id: course.id }
        end
        let!(:original_filename) { exam_template.filename }

        it 'does not update the exam template file' do
          expect(exam_template.reload.filename).to eq original_filename
        end

        it 'displays a flash error message' do
          expect(flash[:error]).to have_message(I18n.t('exam_templates.update.failure'))
        end

        it 'responds with 302' do
          expect(response).to have_http_status :found
        end
      end
    end

    describe '#show_cover' do
      subject(:show_cover) do
        get_as user, :show_cover, params: { course_id: course.id, id: exam_template.id }
      end

      let(:cover_file) { File.join(exam_template.base_path, 'cover.jpg') }

      before { FileUtils.rm_f(cover_file) }
      after { FileUtils.rm_f(cover_file) }

      context 'when the cover page exists' do
        before do
          FileUtils.cp(Rails.root.join('spec/fixtures/files/page_white_text.png'), cover_file)
        end

        it 'sends the cover page inline' do
          show_cover

          expect(response).to have_http_status :ok
          expect(response.headers['Content-Disposition']).to include('inline', 'cover.jpg')
          expect(response.body).to eq File.binread(cover_file)
        end
      end

      context 'when the cover page does not exist' do
        it 'responds with 404' do
          show_cover

          expect(response).to have_http_status :not_found
        end
      end
    end

    describe '#destroy' do
      before { delete_as user, :destroy, params: { id: exam_template.id, course_id: course.id } }

      it('should respond with 302') { expect(response).to have_http_status :found }
    end

    describe '#split' do
      let(:pdf) { fixture_file_upload(File.join('scanned_exams', 'midterm1-v2-test.pdf'), 'application/pdf') }
      let(:invalid_pdf) { fixture_file_upload('empty_file', 'text/yaml') }

      context 'with valid parameters' do
        before do
          patch_as user, :split, params: { assignment_id: exam_template.assignment.id,
                                           course_id: course.id,
                                           exam_template_id: exam_template.id,
                                           pdf_to_split: pdf }
        end

        it 'should respond with 200' do
          expect(response).to have_http_status :ok
        end

        it 'should send no error message' do
          expect(flash[:error]).to be_nil
        end
      end

      context 'with no exam template' do
        before do
          patch_as user, :split, params: { assignment_id: exam_template.assignment.id,
                                           course_id: course.id }
        end

        it 'should respond with 400' do
          expect(response).to have_http_status :bad_request
        end

        it 'should send appropriate error message' do
          expect(flash[:error]).to have_message(I18n.t('exam_templates.upload_scans.search_failure'))
        end
      end

      context 'with no uploaded pdf' do
        before do
          patch_as user, :split, params: { assignment_id: exam_template.assignment.id,
                                           course_id: course.id,
                                           exam_template_id: exam_template.id }
        end

        it 'should respond with 400' do
          expect(response).to have_http_status :bad_request
        end

        it 'should send appropriate error message' do
          expect(flash[:error]).to have_message(I18n.t('exam_templates.upload_scans.missing'))
        end
      end

      context 'with incorrect file type' do
        before do
          patch_as user, :split, params: { assignment_id: exam_template.assignment.id,
                                           course_id: course.id,
                                           exam_template_id: exam_template.id,
                                           pdf_to_split: invalid_pdf }
        end

        it 'should respond with 400' do
          expect(response).to have_http_status :bad_request
        end

        it 'should send appropriate error message' do
          expect(flash[:error]).to have_message(I18n.t('exam_templates.upload_scans.invalid'))
        end
      end
    end

    describe '#fix_error' do
      let(:split_pdf_log) { create(:split_pdf_log, exam_template: exam_template) }
      let(:split_page) { create(:split_page, split_pdf_log: split_pdf_log) }
      let(:split_page_id) { split_page.id }
      let(:copy_number) { 1 }
      let(:page_number) { 1 }

      before do
        filename = "#{split_page_id}.pdf"
        error_file = File.join(exam_template.base_path, 'error', filename)
        complete_page = File.join(exam_template.base_path, 'complete', copy_number.to_s, page_number.to_s)
        incomplete_page = File.join(exam_template.base_path, 'incomplete', copy_number.to_s, page_number.to_s)

        allow(File).to receive(:exist?).and_call_original
        allow(File).to receive(:exist?).with(error_file).and_return(true)
        allow(File).to receive(:exist?).with(complete_page).and_return(false)
        allow(File).to receive(:exist?).with(incomplete_page).and_return(false)
        allow(FileUtils).to receive(:mv).and_call_original
        allow(FileUtils).to receive(:mv).with(error_file, anything)
        allow(File).to receive(:rename).and_call_original
        allow(File).to receive(:rename).with(end_with(filename), anything)
        post_as user, :fix_error,
                params: { course_id: course.id,
                          id: exam_template.id,
                          commit: 'Save',
                          split_pdf_log_id: split_pdf_log.id,
                          split_page_id: split_page_id,
                          copy_number: copy_number,
                          page_number: page_number }
      end

      it 'does not collect the submission when the paper is still incomplete' do
        expect(flash[:error]).to be_nil
        expect(split_page.reload.status).to eq 'FIXED'
        group = Group.find_by!(group_name: "#{exam_template.name}_paper_#{copy_number}")
        grouping = exam_template.assignment.groupings.find_by!(group_id: group.id)
        expect(grouping.is_collected?).to be false
      end

      context 'when the split page id does not exist' do
        let(:split_page_id) { -1 }

        it 'responds with 404' do
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when the error page does not exist' do
        it 'reports an error' do
          error_file = File.join(exam_template.base_path, 'error', "#{split_page_id}.pdf")
          allow(File).to receive(:exist?).with(error_file).and_return(false)
          post_as user, :fix_error,
                  params: { course_id: course.id,
                            id: exam_template.id,
                            commit: 'Save',
                            split_pdf_log_id: split_pdf_log.id,
                            split_page_id: split_page_id,
                            copy_number: copy_number,
                            page_number: page_number }

          expect(flash[:error]).not_to be_empty
          expect(response.body).to eq("#{split_page_id}.pdf")
        end
      end

      context 'when the copy number is blank' do
        let(:copy_number) { nil }

        it 'reports an error' do
          expect(flash[:error]).not_to be_empty
          expect(response.body).to eq("#{split_page_id}.pdf")
        end
      end

      context 'when the copy number is not an int' do
        let(:copy_number) { 'not an int' }

        it 'reports an error' do
          expect(flash[:error]).not_to be_empty
          expect(response.body).to eq("#{split_page_id}.pdf")
        end
      end

      context 'when the copy number is invalid' do
        let(:copy_number) { -1 }

        it 'reports an error' do
          expect(flash[:error]).not_to be_empty
          expect(response.body).to eq("#{split_page_id}.pdf")
        end
      end

      context 'when the page number is blank' do
        let(:page_number) { nil }

        it 'reports an error' do
          expect(flash[:error]).not_to be_empty
          expect(response.body).to eq("#{split_page_id}.pdf")
        end
      end

      context 'when the page number is invalid' do
        let(:page_number) { 'not an int' }

        it 'reports an error' do
          expect(flash[:error]).not_to be_empty
          expect(response.body).to eq("#{split_page_id}.pdf")
        end
      end

      context 'when the page number exceeds the exam template page count' do
        let(:page_number) { exam_template.num_pages + 1 }

        it 'reports an error' do
          expect(flash[:error]).not_to be_empty
          expect(response.body).to eq("#{split_page_id}.pdf")
        end
      end
    end

    describe '#fix_error completing a paper' do
      subject(:fix_error) do
        post_as user, :fix_error,
                params: { course_id: course.id,
                          id: exam_template.id,
                          commit: 'Save',
                          split_page_id: split_page_id,
                          copy_number: copy_number,
                          page_number: page_number,
                          split_pdf_log_id: split_pdf_log.id,
                          rotation: rotation }
      end

      let(:copy_number) { 1 }
      let(:page_number) { 1 }
      let(:rotation) { '0' }
      let(:group) do
 create(:group, group_name: "#{exam_template.name}_paper_#{copy_number}",
                repo_name: "#{exam_template.name}_paper_#{copy_number}", course: course)
      end
      let!(:grouping) { create(:grouping, group: group, assignment: exam_template.assignment) }
      let(:split_pdf_log) { create(:split_pdf_log, exam_template: exam_template) }
      let(:split_page) do
 create(:split_page, split_pdf_log: split_pdf_log, group: group, exam_page_number: page_number)
      end
      let(:split_page_id) { split_page.id }
      let(:incomplete_dir) { File.join(exam_template.base_path, 'incomplete', copy_number.to_s) }
      let(:renamed_page_pdf) { File.join(incomplete_dir, "#{page_number}.pdf") }

      before do
        (2..6).each do |n|
          create(:split_page, split_pdf_log: split_pdf_log, group: group,
                              exam_page_number: n, status: 'Saved to incomplete directory')
        end

        filename = "#{split_page_id}.pdf"
        error_file = File.join(exam_template.base_path, 'error', filename)
        complete_page = File.join(exam_template.base_path, 'complete', copy_number.to_s, page_number.to_s)
        incomplete_page = File.join(exam_template.base_path, 'incomplete', copy_number.to_s, page_number.to_s)

        allow(File).to receive(:exist?).and_call_original
        allow(File).to receive(:exist?).with(error_file).and_return(true)

        allow(File).to receive(:exist?).with(complete_page).and_return(false)
        allow(File).to receive(:exist?).with(incomplete_page).and_return(false)
        allow(File).to receive(:exist?).with(renamed_page_pdf).and_return(false)

        allow(FileUtils).to receive(:mv).and_call_original
        allow(FileUtils).to receive(:mv).with(error_file, incomplete_dir)
        allow(File).to receive(:rename).and_call_original
        allow(File).to receive(:rename).with(File.join(incomplete_dir, filename), renamed_page_pdf)
      end

      it 'automatically collects the submission' do
        fix_error

        expect(grouping.reload.is_collected?).to be true
      end

      context 'when rotating a sideways page to the right' do
        let(:rotation) { '90' }

        it 'rotates the page 90 degrees clockwise' do
          page = CombinePDF.create_page
          pdf = instance_double(CombinePDF::PDF, pages: [page])
          allow(CombinePDF).to receive(:load).with(renamed_page_pdf).and_return(pdf)
          allow(page).to receive(:[]=).and_call_original
          expect(page).to receive(:[]=).with(:Rotate, 90.0).and_call_original
          expect(File).to receive(:binwrite).with(renamed_page_pdf, kind_of(String))

          fix_error
        end
      end

      context 'when rotating a sideways page to the left' do
        let(:rotation) { '270' }

        it 'rotates the page 90 degrees counterclockwise' do
          page = CombinePDF.create_page
          pdf = instance_double(CombinePDF::PDF, pages: [page])
          allow(CombinePDF).to receive(:load).with(renamed_page_pdf).and_return(pdf)
          allow(page).to receive(:[]=).and_call_original
          expect(page).to receive(:[]=).with(:Rotate, 270.0).and_call_original
          expect(File).to receive(:binwrite).with(renamed_page_pdf, kind_of(String))

          fix_error
        end
      end

      context 'when rotating an upside-down page' do
        let(:rotation) { '180' }

        it 'rotates the page 180 degrees' do
          page = CombinePDF.create_page
          pdf = instance_double(CombinePDF::PDF, pages: [page])
          allow(CombinePDF).to receive(:load).with(renamed_page_pdf).and_return(pdf)
          allow(page).to receive(:[]=).and_call_original
          expect(page).to receive(:[]=).with(:Rotate, 180.0).and_call_original
          expect(File).to receive(:binwrite).with(renamed_page_pdf, kind_of(String))

          fix_error
        end
      end
    end

    describe '#view_logs' do
      context 'when format is js' do
        render_views
        before do
          get_as user, :view_logs, format: 'js',
                                   params: { assignment_id: exam_template.assignment.id, course_id: course.id }
        end

        it('should respond with 200') { expect(response).to have_http_status :ok }

        it 'passes template division data to init_upload_scans_form' do
          expect(response.body).to include('upload_scans_form')
          expect(response.body).to include('template_division_count')
          expect(response.body).to include('init_upload_scans_form(examTemplateData)')
          expect(response.body).to include(exam_template.id.to_s)
        end
      end

      context 'when format is json' do
        let(:split_pdf_log) { create(:split_pdf_log, exam_template: exam_template) }
        let(:group) { create(:group, course: course) }

        def group_data_for(response)
          response.parsed_body.first['group_data']
        end

        context 'when a group has every expected page scanned' do
          before do
            (1..exam_template.num_pages).each do |page_num|
              create(:split_page, split_pdf_log: split_pdf_log, group: group,
                                  exam_page_number: page_num, status: 'Saved to complete directory')
            end
            get_as user, :view_logs, format: 'json',
                                     params: { assignment_id: exam_template.assignment.id, course_id: course.id }
          end

          it 'excludes the group from group_data since it has no missing pages' do
            entry = group_data_for(response).find { |g| g['group'] == group.group_name }
            expect(entry).to be_nil
          end
        end

        context 'when a group is partially scanned' do
          let(:pages_scanned) { 4 }

          before do
            (1..pages_scanned).each do |page_num|
              create(:split_page, split_pdf_log: split_pdf_log, group: group,
                                  exam_page_number: page_num, status: 'Saved to incomplete directory')
            end
            get_as user, :view_logs, format: 'json',
                                     params: { assignment_id: exam_template.assignment.id, course_id: course.id }
          end

          it 'reports the group with the correct missing page numbers' do
            entry = group_data_for(response).find { |g| g['group'] == group.group_name }
            expect(entry['missing_pages']).to eq(((pages_scanned + 1)..exam_template.num_pages).to_a)
          end
        end
      end
    end

    describe '#download_generate' do
      context 'when the filename is invalid' do
        before do
          get_as user, :download_generate,
                 params: { assignment_id: exam_template.assignment.id, course_id: course.id, id: exam_template.id,
                           file_name: '../../a.pdf' }
        end

        it 'responds with an error status code' do
          expect(response).to have_http_status(:unprocessable_content)
        end
      end
    end

    describe '#download_error_file' do
      context 'when the filename is invalid' do
        before do
          get_as user, :download_error_file,
                 params: { assignment_id: exam_template.assignment.id, course_id: course.id, id: exam_template.id,
                           file_name: '../../a.pdf' }
        end

        it 'responds with an error status code' do
          expect(response).to have_http_status(:unprocessable_content)
        end
      end
    end
  end

  shared_examples 'scoped split PDF log and split page lookups' do
    let(:error) { 'ERROR: QR code not found' }
    let(:own_log) { create(:split_pdf_log, exam_template: exam_template, role: user) }
    let(:own_page) { create(:split_page, split_pdf_log: own_log, group: nil, status: error) }
    let(:other_course) { create(:course) }
    let(:other_template) do
      create(:exam_template_midterm, assignment: create(:assignment_for_scanned_exam, course: other_course))
    end
    let(:other_log) do
      create(:split_pdf_log, exam_template: other_template, role: create(:instructor, course: other_course))
    end
    let(:other_page) { create(:split_page, split_pdf_log: other_log, group: nil, status: error) }
    let(:sibling_template) do
      create(:exam_template_midterm, assignment: create(:assignment_for_scanned_exam, course: course))
    end
    let(:sibling_log) { create(:split_pdf_log, exam_template: sibling_template, role: user) }
    let(:sibling_page) do
      create(:split_page, split_pdf_log: sibling_log, group: nil, status: error)
    end

    def assign_errors(log, page = nil)
      get_as user, :assign_errors,
             params: { course_id: course.id, id: exam_template.id, split_pdf_log_id: log.id, split_page_id: page&.id }
    end

    def fix_error(log, page_id, commit: 'Skip')
      post_as user, :fix_error,
              params: { course_id: course.id, id: exam_template.id, split_pdf_log_id: log.id,
                        split_page_id: page_id, commit: commit, copy_number: 1, page_number: 1 }
    end

    describe '#assign_errors' do
      it 'shows a log of this exam template' do
        assign_errors(own_log, own_page)
        expect(response).to have_http_status(:ok)
      end

      it 'shows a log when the given page is already fixed' do
        own_page
        fixed = create(:split_page, split_pdf_log: own_log, group: nil, status: 'FIXED')
        assign_errors(own_log, fixed)
        expect(response).to have_http_status(:ok)
      end

      it 'responds with 404 for a log of another course' do
        assign_errors(other_log)
        expect(response).to have_http_status(:not_found)
      end

      it 'responds with 404 for a log of another exam template in the same course' do
        assign_errors(sibling_log)
        expect(response).to have_http_status(:not_found)
      end

      it 'responds with 404 for a missing log' do
        get_as user, :assign_errors, params: { course_id: course.id, id: exam_template.id, split_pdf_log_id: -1 }
        expect(response).to have_http_status(:not_found)
      end

      it 'responds with 404 for a page of another log' do
        assign_errors(own_log, other_page)
        expect(response).to have_http_status(:not_found)
      end
    end

    describe '#fix_error' do
      it 'returns the next error page of this exam template' do
        own_page
        fix_error(own_log, 0)
        expect(response.body).to eq("#{own_page.id}.pdf")
      end

      it 'skips past a page of another log to the next error page of this log' do
        own_page
        fix_error(own_log, other_page.id)
        expect(response.body).to eq("#{own_page.id}.pdf")
      end

      it 'responds with 404 for a log of another course' do
        other_page
        fix_error(other_log, 0)
        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include("#{other_page.id}.pdf")
      end

      it 'responds with 404 for a log of another exam template in the same course' do
        sibling_page
        fix_error(sibling_log, 0)
        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include("#{sibling_page.id}.pdf")
      end

      context 'when saving' do
        let(:target) { sibling_page }

        before do
          sibling_error = File.join(sibling_template.base_path, 'error', "#{sibling_page.id}.pdf")
          allow(File).to receive(:exist?).and_call_original
          allow(File).to receive(:exist?).with(sibling_error).and_return(true)
          allow(File).to receive(:exist?).with(File.join(exam_template.base_path, 'error', "#{target.id}.pdf"))
                                         .and_return(true)
          allow(FileUtils).to receive(:mv)
          allow(File).to receive(:rename)
        end

        shared_examples 'leaves the page alone' do
          it 'responds with 404, keeps the page in error and moves no file' do
            expect(FileUtils).not_to receive(:mv)
            fix_error(own_log, page_param, commit: 'Save')
            expect(response).to have_http_status(:not_found)
            expect(target.reload.status).to start_with('ERROR')
          end

          it 'creates no group' do
            expect { fix_error(own_log, page_param, commit: 'Save') }.not_to(change { Group.count })
          end
        end

        context 'with a page of another exam template in the same course' do
          let(:page_param) { sibling_page.id }

          it_behaves_like 'leaves the page alone'
        end

        context 'with the path to a page of another exam template in the same course' do
          let(:page_param) do
            "../../../#{sibling_template.assignment.id}/#{sibling_template.id}/error/#{sibling_page.id}"
          end

          it_behaves_like 'leaves the page alone'
        end

        context 'with a page of another course' do
          let(:target) { other_page }
          let(:page_param) { other_page.id }

          it_behaves_like 'leaves the page alone'
        end

        context 'with a page id followed by text' do
          let(:target) { own_page }
          let(:page_param) { "#{own_page.id}abc" }

          it_behaves_like 'leaves the page alone'
        end
      end
    end
  end

  describe 'split PDF log and split page lookups' do
    context 'as an instructor' do
      let(:user) { create(:instructor, course: course) }

      it_behaves_like 'scoped split PDF log and split page lookups'
    end

    context 'as a grader who manages assessments' do
      let(:user) { create(:ta, course: course, manage_assessments: true) }

      it_behaves_like 'scoped split PDF log and split page lookups'
    end
  end

  describe 'When the user is instructor' do
    let(:user) { create(:instructor) }

    it_behaves_like 'An authorized instructor or grader managing exam templates'
  end

  describe 'When the user is grader' do
    context 'When grader is allowed to manage exam template' do
      let(:user) { create(:ta, manage_assessments: true) }

      it_behaves_like 'An authorized instructor or grader managing exam templates'
    end

    context 'When grader is not allowed to manage exam template' do
      # By default all the grader permissions are set to false
      let(:user) { create(:ta) }

      describe '#index' do
        before { get_as user, :index, params: { assignment_id: exam_template.assignment.id, course_id: course.id } }

        it('should respond with 403') { expect(response).to have_http_status :forbidden }
      end

      describe '#create' do
        let(:file_io) { fixture_file_upload('scanned_exams/midterm1-v2-test.pdf') }
        let(:params) do
          { create_template: { file_io: file_io, name: 'Template 1' },
            assignment_id: exam_template.assignment.id, course_id: course.id }
        end

        before { post_as user, :create, params: params }

        it('should respond with 403') { expect(response).to have_http_status :forbidden }
      end

      describe '#edit' do
        it 'should respond with 403 with html format' do
          get_as user, :edit, format: 'html', params: { course_id: course.id, id: exam_template.id }
          expect(response).to have_http_status :forbidden
        end

        it 'should respond with 403 with js format' do
          get_as user, :edit, format: 'js', params: { course_id: course.id, id: exam_template.id }
          expect(response).to have_http_status :forbidden
        end
      end

      describe '#update' do
        let(:params) do
          { exam_template: { name: 'template-1' },
            id: exam_template.id, course_id: course.id }
        end

        before { put_as user, :update, params: params }

        it('should respond with 403') { expect(response).to have_http_status :forbidden }
      end

      describe '#destroy' do
        before do
          delete_as user, :destroy, params: { id: exam_template.id, course_id: course.id }
        end

        it('should respond with 403') { expect(response).to have_http_status :forbidden }
      end

      describe '#view_logs' do
        before { get_as user, :view_logs, params: { assignment_id: exam_template.assignment.id, course_id: course.id } }

        it('should respond with 403') { expect(response).to have_http_status :forbidden }
      end

      describe '#assign_errors' do
        before do
          log = create(:split_pdf_log, exam_template: exam_template, role: create(:instructor, course: course))
          get_as user, :assign_errors, params: { course_id: course.id, id: exam_template.id, split_pdf_log_id: log.id }
        end

        it('should respond with 403') { expect(response).to have_http_status :forbidden }
      end

      describe '#fix_error' do
        before do
          log = create(:split_pdf_log, exam_template: exam_template, role: create(:instructor, course: course))
          post_as user, :fix_error, params: { course_id: course.id, id: exam_template.id, split_pdf_log_id: log.id }
        end

        it('should respond with 403') { expect(response).to have_http_status :forbidden }
      end
    end
  end
end
