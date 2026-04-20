(defsystem "dag-plot"
  :description "A portable (JS/browser) based library to plot dags."
  :depends-on ("hunchentoot"
               "shasht")
  :components ((:file "dag-plot")))
