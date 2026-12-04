import * as i0 from '@angular/core';

// A directive as a package's declaration file holds it, with the
// definition Angular's compiler writes there in place of its decorators
// and initializers.
export declare class PackagedBase {
    label: i0.InputSignal<string>;
    renamed: string;
    legacy: string;
    value: i0.ModelSignal<number>;
    picked: i0.OutputEmitterRef<string>;
    static ɵfac: i0.ɵɵFactoryDeclaration<PackagedBase, never>;
    static ɵdir: i0.ɵɵDirectiveDeclaration<PackagedBase, never, never, { "label": { "alias": "label"; "required": false; "isSignal": true; }; "renamed": { "alias": "packagedAlias"; "required": false; }; "legacy": "legacyAlias"; "value": { "alias": "value"; "required": false; "isSignal": true; }; }, { "picked": "picked"; "value": "valueChange"; }, never, never, true, never>;
}
