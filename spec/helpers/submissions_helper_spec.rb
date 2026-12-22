describe SubmissionsHelper do
  describe '#get_file_info' do
    let(:assignment) { create(:assignment) }
    let(:grouping) { create(:grouping_with_inviter_and_submission, assignment: assignment) }
    let(:file_name) { 'test.zip' }
    let(:revision_identifier) { grouping.current_submission_used.revision_identifier }
    let(:helpers) { ActionController::Base.helpers }
    let(:file_obj) do
      Repository::RevisionFile.new(
        revision_identifier,
        name: file_name,
        path: grouping.assignment.repository_folder,
        mime_type: 'application/zip',
        last_modified_date: Time.current,
        submitted_date: Time.current
      )
    end

    it 'should generate and return the file url with correct assignment id' do
      file_info = get_file_info('test.zip', file_obj, assignment.course.id,
                                assignment.id, revision_identifier, '', grouping.id)
      expect(file_info[:url].match(%r{/assignments/(\d*)/})[1]).to eq(assignment.id.to_s)
    end
  end

  describe '#sanitize_rendered_html' do
    it 'removes the elements that collect input' do
      html = '<p>Result</p><form action="https://example.com"><input name="password"><button>Log in</button></form>'
      expect(helper.sanitize_rendered_html(html)).to eq '<p>Result</p>'
    end

    it 'removes scripts' do
      expect(helper.sanitize_rendered_html('<p>Result</p><script>alert(1)</script>')).to eq '<p>Result</p>'
    end

    it 'keeps the text and the style of a table' do
      html = '<table style="text-align:right;"><tbody><tr><td>1</td></tr></tbody></table>'
      expect(helper.sanitize_rendered_html(html)).to eq html
    end
  end
end
