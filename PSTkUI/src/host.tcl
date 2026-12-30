# Runs Tcl/Tk for PSTkUI in a separate process. Started by ProcessEngine.cs.
#
# Only one side works at a time. PSTkUI sends a request and waits for its result. Until then,
# this process may send "call" and "pulse" messages. PSTkUI answers each of them with "return",
# possibly after sending further requests.
#
# A message consists of the number of fields and the size of the rest in bytes, followed by the
# fields. A field is its size in bytes and text in UTF-16. All numbers are 32-bit integers.

namespace eval ::pstkui {
    variable wake 0
    variable module [file dirname [file dirname [file normalize [info script]]]]
}

proc ::pstkui::send {args} {
    set body {}
    foreach field $args {
        set bytes [encoding convertto unicode $field]
        append body [binary format n [string length $bytes]] $bytes
    }
    # Without PSTkUI on the other side, there is nothing left to do.
    if {[catch {
        puts -nonewline stdout [binary format nn [llength $args] [string length $body]]
        puts -nonewline stdout $body
        flush stdout
    }]} { exit }
}

proc ::pstkui::receive {} {
    if {[binary scan [read stdin 8] nn count size] != 2} { exit }
    set body [read stdin $size]
    set fields {}
    set offset 0
    while {[incr count -1] >= 0} {
        binary scan $body @${offset}n length
        incr offset 4
        lappend fields [encoding convertfrom unicode [string range $body $offset [expr {$offset + $length - 1}]]]
        incr offset $length
    }
    return $fields
}

# Handles requests until PSTkUI answers the last message, and returns that answer.
proc ::pstkui::serve {} {
    while 1 {
        set arguments [lassign [receive] request app]
        set code 0
        set result {}
        switch -- $request {
            return { return [list $app {*}$arguments] }
            eval { set code [catch {interp eval $app $arguments} result] }
            list {
                set code [catch {interp eval $app $arguments} result]
                if {$code != 1 && ![catch {llength $result} message]} {
                    send result $code {*}$result
                    continue
                }
                if {$code != 1} { set code 1; set result $message }
            }
            step { vwait ::pstkui::wake }
            alias { interp alias $app [lindex $arguments 0] {} ::pstkui::call $app [lindex $arguments 0] }
            create {
                set code [catch {create $app {*}$arguments} result]
                if {$code} { catch {interp delete $app} }
            }
            delete { interp delete $app }
        }
        send result $code $result
    }
}

proc ::pstkui::create {app applicationName locale} {
    variable module
    interp create $app
    interp hide $app puts
    interp alias $app puts {} ::pstkui::output $app
    interp eval $app [list set argv0 $applicationName]
    interp eval $app {set argv {}; set argc 0; set tcl_interactive 0}
    # On Linux, Tk draws the standard dialogs itself. Use the display language of PowerShell for them.
    interp eval $app {package require msgcat}
    if {$locale ne ""} { interp eval $app [list ::msgcat::mclocale $locale] }
    interp eval $app {package require Tk 8.6}
    foreach folder [glob -nocomplain -directory $module -type d *-*] {
        interp eval $app [list ::msgcat::mcload $folder]
    }
    # The windows of other applications live in the same process.
    interp eval $app {rename exit {}}
}

# Target of all commands that run a script block.
proc ::pstkui::call {app name args} {
    send call $app $name {*}$args
    lassign [serve] code value
    set ::pstkui::wake 1
    return -code $code $value
}

# Lets PowerShell handle Ctrl+C and its own events while Tk is handling events.
proc ::pstkui::pulse {} {
    after 100 ::pstkui::pulse
    send pulse
    lassign [serve] code app
    if {$app ne ""} { catch {interp eval $app {destroy .}} }
    set ::pstkui::wake 1
}

# Replaces puts, because the standard output carries the messages.
proc ::pstkui::output {app args} {
    set options [lrange $args 0 end-1]
    set end \n
    if {[lindex $options 0] eq "-nonewline"} {
        set end {}
        set options [lrange $options 1 end]
    }
    if {$options in {{} stdout stderr}} {
        send output [lindex $args end]$end
    } else {
        interp invokehidden $app puts {*}$args
    }
}

encoding system utf-8
fconfigure stdin -translation binary
fconfigure stdout -translation binary
after 100 ::pstkui::pulse
::pstkui::serve
