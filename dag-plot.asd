(defsystem "dag-plot"
  :description "A portable (JS/browser) based library to plot dags."
  :depends-on ("hunchentoot"
               "shasht"
               "trivial-open-browser")
  :components ((:file "dag-plot")))
