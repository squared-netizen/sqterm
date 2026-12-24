// sqterm — its API for the sqterm-* commands (docs/install-api.md).
//
// This file is YOURS (ownership class: seeded), like entry.cpp.
//
// A Unix socket in the prefix, $PREFIX/var/run/sqterm.sock, which only
// sqterm's own Linux user can reach: the user every shell and program in
// sqterm runs as, and nothing else on the phone. One JSON request and one
// JSON response a connection, as the SDK's tools speak (squared's
// docs/developer/sdk-tools.md):
//
//   {"sq": 1, "command": "status", "args": {}}
//   {"sq": 1, "command": "launch", "args": {"package": "dev.me.game"}}
//   {"sq": 1, "command": "install", "args": {"apk": "/abs/path/game.apk"}}
//   {"sq": 1, "command": "uninstall", "args": {"package": "dev.me.game"}}
//   {"sq": 1, "command": "open", "args": {"target": "/abs/path/a.pdf"}}
//
//   {"sq": 1, "ok": true, "result": {...}}
//   {"sq": 1, "ok": false, "error": {"code": "...", "message": "..."}}
//
// A request with "progress": true gets, before its response, a line for
// each step a person would want to see, {"sq": 1, "progress": "..."}: what
// an install is waiting on, so it never waits in silence.
//
// Each connection is served on a thread of its own, attached to the VM, so a
// status or a launch never waits behind an install; every Java call opens a
// local frame and closes it. Android is reached through the application's
// context, which lives as long as the process.
//
// install and uninstall go through PackageInstaller, which answers through
// an IntentSender: a PendingIntent to squared's shim receiver,
// dev.squared.ResultReceiver, whose onReceive is native (on_receive, on the
// main thread). Android's confirmation screen arrives that way first
// (STATUS_PENDING_USER_ACTION). Android lets sqterm start it only while
// sqterm is on screen, and blocks it in silence otherwise; so it is started
// at once when sqterm is in front, and kept for the moment sqterm comes back
// (on_resume) when it is not. The final status then wakes the request
// waiting on its thread. A request whose command has gone (Ctrl+C, the
// shell closed) is abandoned, so its prompt never turns up later; a new
// install replaces one still waiting.
//
// open hands a file or a link to Android (as termux-open): a file as a
// content:// URI from squared's shim provider, dev.squared.FileProvider,
// whose methods are native here and serve only the files open named.

#pragma once

#include <android/native_activity.h>
#include <jni.h>

import std;

namespace sq_android {

class Api final {
public:
    /// Once a process, from the activity's onCreate (Android's UI thread):
    /// keeps the application's context and starts serving. False when the
    /// socket could not be made (said in the log; sqterm runs on without it).
    bool start(ANativeActivity* activity) noexcept;
    /// Each time an activity is made, after the glue has set its callbacks
    /// (ANativeActivity_onCreate): follows onResume and onPause, so a
    /// confirmation waits for sqterm to be on screen.
    void watch(ANativeActivity* activity) noexcept;

    /// The socket's path: the prefix's var/run/sqterm.sock.
    [[nodiscard]] const std::string& path() const noexcept { return path_; }

    Api() = default;
    Api(const Api&) = delete;
    Api& operator=(const Api&) = delete;

private:
    void serve(std::stop_token stop) noexcept;
    void answer(int connection, JNIEnv* env) noexcept;
    std::string handle(std::string_view request, int connection, JNIEnv* env) noexcept;
    /// The installed APK's path (Context.getPackageCodePath), or "".
    std::string apk_path(JNIEnv* env) noexcept;
    /// Starts the package's launcher activity: "" when it did, else why not.
    std::string launch(JNIEnv* env, const std::string& package) noexcept;
    /// Hands a file or a link to Android (ACTION_VIEW, or ACTION_SEND):
    /// "" when an app took it, else why not.
    std::string open(JNIEnv* env, const std::string& target, bool send, bool chooser, std::string type) noexcept;
    /// An installed package's versionCode (PackageInfo.getLongVersionCode).
    std::optional<std::int64_t> version_code(JNIEnv* env, const std::string& package) noexcept;
    /// sqterm's PackageInstaller; a local reference (in the caller's frame).
    jobject package_installer(JNIEnv* env) noexcept;
    /// Whether Android lets sqterm install (Settings, "Install unknown apps").
    bool can_install(JNIEnv* env) noexcept;
    /// Abandons sqterm's own sessions an earlier process left: their prompts
    /// would otherwise turn up with nobody waiting.
    void abandon_leftovers(JNIEnv* env) noexcept;
    /// Abandons one install session (nothing when it is already over).
    void abandon(JNIEnv* env, int session) noexcept;

    /// What PackageInstaller said in the end.
    struct Outcome {
        int status = 1;           // PackageInstaller.STATUS_*; 1, STATUS_FAILURE, when unknown
        std::string message;      // its EXTRA_STATUS_MESSAGE
        std::string package;      // its EXTRA_PACKAGE_NAME
    };
    /// One install or uninstall, from commit to Android's final status.
    struct Request {
        bool installing = true;
        int session = -1;                // an install's session, to abandon
        std::optional<Outcome> outcome;  // the final status, when it came
        std::deque<std::string> notes;   // progress for the waiting command
        jobject confirm = nullptr;       // Android's screen, kept for sqterm's return (a global reference)
        bool asked = false;              // STATUS_PENDING_USER_ACTION came
        bool replaced = false;           // a newer install took its place
    };
    /// Installs the APK and waits for Android's answer; std::nullopt (why in
    /// `why`) when it could not even be asked, or no answer came.
    std::optional<Outcome> install(JNIEnv* env, const std::string& apk, int connection, bool progress,
                                   std::string& why) noexcept;
    std::optional<Outcome> uninstall(JNIEnv* env, const std::string& package, int connection, bool progress,
                                     std::string& why) noexcept;
    /// An IntentSender that brings request `id`'s result to on_receive.
    jobject result_sender(JNIEnv* env, int id) noexcept;
    /// Waits for request `id`'s final status, passing its notes on when
    /// `progress`: 10 minutes at most (a person is answering), and no longer
    /// than the command that asked (its end of `connection` closed).
    std::optional<Outcome> wait_for(JNIEnv* env, int id, int connection, bool progress, std::string& why) noexcept;
    /// A note for request `id`'s command (results_mutex_ held).
    void note(int id, std::string text);
    /// Starts Android's confirmation (on the main thread): false when it
    /// could not be started.
    bool start_confirmation(JNIEnv* env, jobject confirm, std::string& why) noexcept;
    /// dev.squared.ResultReceiver.onReceive(Context, Intent), on the main thread.
    static void on_receive(JNIEnv* env, jobject receiver, jobject context, jobject intent);
    bool register_receiver(ANativeActivity* activity) noexcept;
    bool register_provider(ANativeActivity* activity) noexcept;
    static void on_resume(ANativeActivity* activity);
    static void on_pause(ANativeActivity* activity);

    /// dev.squared.FileProvider's natives (any binder thread).
    static jstring provider_type(JNIEnv* env, jobject self, jobject uri);
    static jobject provider_open(JNIEnv* env, jobject self, jobject uri, jstring mode);
    static jobject provider_query(JNIEnv* env, jobject self, jobject uri, jobjectArray projection, jstring selection,
                                  jobjectArray selection_args, jstring sort);
    static jobject provider_insert(JNIEnv* env, jobject self, jobject uri, jobject values);
    static jint provider_update(JNIEnv* env, jobject self, jobject uri, jobject values, jstring selection,
                                jobjectArray selection_args);
    static jint provider_delete(JNIEnv* env, jobject self, jobject uri, jstring selection, jobjectArray selection_args);
    /// The file a provider URI names: its path, or "" for none it knows.
    std::string shared_file(JNIEnv* env, jobject uri);

    JavaVM* vm_ = nullptr;
    jobject context_ = nullptr;  // the application's: a global reference
    int api_level_ = 0;
    std::string path_;
    std::string authority_;  // the provider's: the package name and ".files"
    int listen_fd_ = -1;
    bool receiver_ = false;  // the shim's onReceive registered
    bool provider_ = false;  // the shim provider's natives registered
    std::atomic<bool> in_front_{false};  // the activity is resumed
    std::atomic<int> connections_{0};    // served now, each on its thread

    std::mutex results_mutex_;
    std::condition_variable results_changed_;
    std::map<int, Request> requests_;  // waiting installs and uninstalls, by id
    int next_request_ = 1;             // seeded from the clock in start()

    std::mutex files_mutex_;
    std::map<std::string, std::string> files_;  // token -> path: what open shared
    std::deque<std::string> file_order_;        // tokens, oldest first

    std::jthread thread_;  // last: stopped before the rest goes
};

/// The process's one Api.
Api& api() noexcept;

}  // namespace sq_android
