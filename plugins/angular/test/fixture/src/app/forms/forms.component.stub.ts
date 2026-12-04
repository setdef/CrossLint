import * as ng from '@angular/core';

// A stub with none of the component's inputs and outputs, so that each
// one the plugin finds is reported, in a class whose @Component comes
// through a namespace import.
@ng.Component({ selector: 'app-forms', template: '' })
export class FormsComponentStub {}
