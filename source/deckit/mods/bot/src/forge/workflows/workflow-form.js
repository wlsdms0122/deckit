const { styled } = require('../../dom/dom.js');
const { inputsOf } = require('./workflow-inputs.js');
const { muted } = require('../pane/content-ui.js');
let nextError = 0;
const workflowForm = ({ ui, fields, draft }) => {
    const element = styled('div', { display: 'flex', flexDirection: 'column', gap: '14px' });
    const controls = new Map();
    for (const field of fields) {
        const label = styled('div');
        label.className = 'bot-label';
        label.append(styled('span', {}, field.name + (field.optional ? ' · optional' : '')));
        const error = styled('div');
        error.className = 'bot-field-error';
        error.setAttribute('role', 'alert');
        error.id = 'bot-input-error-' + ++nextError;
        const changed = (value) => {
            draft[field.name] = value;
            error.textContent = '';
            focus.removeAttribute('aria-invalid');
        };
        let input, focus;
        if (field.type === 'Bool') {
            const select = ui.select({
                options: [
                    { value: '', label: field.optional ? 'Leave out' : 'Choose…' },
                    { value: 'true', label: 'true' },
                    { value: 'false', label: 'false' },
                ],
                value: draft[field.name] ?? '',
                onChange: (value) => {
                    changed(value);
                    select.set(value);
                },
            });
            input = select.element;
            input.classList.add('bot-select');
            focus = input;
        } else {
            const made = ui.field({
                placeholder: field.type === 'String' ? '' : `${field.type} as JSON`,
                value: draft[field.name] ?? '',
                onInput: changed,
            });
            input = made.element;
            focus = made.input;
        }
        focus.setAttribute('aria-describedby', error.id);
        focus.setAttribute('aria-label', field.name);
        label.append(input);
        if (field.hint) label.append(muted(field.hint));
        label.append(error);
        element.append(label);
        controls.set(field.name, { input, focus, error });
    }
    if (!fields.length) element.append(muted('No inputs required.'));
    return {
        element,
        read() {
            const result = {};
            let first = null;
            for (const field of fields) {
                const control = controls.get(field.name);
                control.error.textContent = '';
                control.focus.removeAttribute('aria-invalid');
                try {
                    Object.assign(result, inputsOf([field], draft));
                } catch (error) {
                    control.error.textContent = error.message;
                    control.focus.setAttribute('aria-invalid', 'true');
                    first ||= control.focus;
                }
            }
            if (first) {
                first.focus();
                return null;
            }
            return result;
        },
        showError(message) {
            const entry = [...controls].find(([name]) => message.startsWith(name + ':'));
            if (!entry) return false;
            const [, control] = entry;
            control.error.textContent = message;
            control.focus.setAttribute('aria-invalid', 'true');
            control.focus.focus();
            return true;
        },
        setBusy(on) {
            for (const control of element.querySelectorAll('input, button')) control.disabled = on;
        },
    };
};
module.exports = { workflowForm };
