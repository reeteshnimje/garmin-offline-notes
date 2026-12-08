import Toybox.Lang;

//! Immutable note model: text content plus creation timestamp
//! (seconds, as returned by Time.now().value()).
class Note {
    var mText as String;
    var mTime as Number;

    function initialize(text, time) {
        mText = text;
        mTime = time;
    }
}
